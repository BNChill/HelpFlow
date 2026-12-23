import os
import sqlite3
import tempfile
import traceback
from datetime import date, datetime, timedelta
from pathlib import Path

from PySide6.QtCore import QObject, Qt, QThread, QUrl, Signal, Slot

from .reports import export_csv, export_pdf, preview_page
from .security import email
from .agent import Agent


def overview(s, days):
    user = s.current()
    where, params = (" WHERE owner_id=?", (user["id"],)) if user["role"] == "employee" else ("", ())
    with s.db.connect() as db:
        rows = db.execute(
            "SELECT category,status,created,closed FROM tickets" + where, params
        ).fetchall()
    result = s.analytics(rows)
    start = date.today() - timedelta(days=days - 1)
    series = [[0] * days for _ in range(2)]
    for r in rows:
        for k, key in enumerate(("created", "closed")):
            if r[key]:
                offset = (datetime.fromisoformat(r[key]).astimezone().date() - start).days
                if 0 <= offset < days:
                    series[k][offset] += 1
    result.update(
        labels=[(start + timedelta(days=i)).strftime("%d.%m") for i in range(days)],
        series=series,
        latest=s.tickets(page=0)["rows"][:6],
    )
    return result


def dispatch(s, op, p, temp):
    if op == "login":
        return s.login(p["email"], p["password"])
    if op == "logout":
        s.logout()
        for name in ("HelpFlow_preview.pdf", "HelpFlow_preview.png"):
            (Path(temp) / name).unlink(missing_ok=True)
        return
    if op == "register":
        return s.register(p["name"], p["email"], p["password"], p["repeat"])
    if op == "request":
        return s.request_reset(p["email"])
    if op == "reset":
        return s.reset_password(p["email"], p["code"], p["password"], p["repeat"])
    user = s.current()
    if op == "profile":
        s.profile(p["name"], p["email"])
        return s.current()
    if op == "password":
        return s.change_password(p["old"], p["password"], p["repeat"])
    if op == "users":
        s.current(("admin",))
        return s.users()
    if op == "user":
        return s.set_user(p["id"], p["role"], int(p["active"]))
    if op == "summary":
        return overview(s, min(30, max(7, p.get("days", 7))))
    if op == "list":
        return s.tickets(
            p["query"], p["category"], p["status"], p["sort"], page=p["page"], mine=p["mine"]
        )
    if op == "open":
        data = s.ticket(p["id"]) if p["id"] else {}
        agents = (
            []
            if user["role"] == "employee"
            else [u for u in s.users() if u["active"] and u["role"] in ("admin", "engineer")]
        )
        return {"data": data, "agents": agents}
    if op == "save":
        return s.save_ticket(
            p["title"],
            p["description"],
            p["category"],
            p["urgency"],
            p["impact"],
            p["id"] or None,
            p["status"],
            p["agent"] or None,
            p["resolution"],
            p.get("expected"),
        )
    if op == "delete":
        return s.delete_ticket(p["id"])
    if op == "agent":
        agent = Agent(s, p["question"], p["weights"])
        return agent.run(p["mode"], p.get("key", ""), p.get("consent", False))
    if op == "ai":
        return s.analyze(p["value"], p.get("id"))
    if op == "rank":
        return s.ranking(tuple(p["weights"]))
    if op == "history":
        return s.history(p["query"], p["action"])
    if op == "pdfPage":
        return preview_page(Path(temp) / "HelpFlow_preview.pdf", p["page"])
    if op in ("export", "preview", "send"):
        if op == "send":
            email(p["email"])
        data = s.report_data(tuple(p["weights"]))
        if op == "export":
            path = Path(QUrl(p["url"]).toLocalFile())
            suffix = ".csv" if p["csv"] else ".pdf"
            if path.suffix.lower() != suffix:
                path = Path(str(path) + suffix)
            with tempfile.NamedTemporaryFile(dir=path.parent, delete=False, suffix=suffix) as out:
                stage = Path(out.name)
            try:
                (export_csv if p["csv"] else export_pdf)(data, stage)
                os.replace(stage, path)
            finally:
                stage.unlink(missing_ok=True)
            with s.db.connect() as db:
                s._log(db, "Экспорт отчёта", suffix.upper()[1:])
            return str(path)
        if op == "preview":
            path = Path(temp) / "HelpFlow_preview.pdf"
            export_pdf(data, path)
            return preview_page(path, 0)
        with tempfile.TemporaryDirectory() as folder:
            path = Path(folder) / "HelpFlow.pdf"
            export_pdf(data, path)
            s.send_report(p["email"], path)
        return
    raise ValueError("Неизвестное действие")


class Bridge(QObject):
    finished = Signal(int, "QVariantMap")
    queued = Signal(int, str, object)

    def __init__(self, service):
        super().__init__()
        self.s = service
        self.folder = tempfile.TemporaryDirectory(ignore_cleanup_errors=True)
        self.worker = QThread()
        self.worker.setObjectName("HelpFlow service")
        self.task = Worker(service, self.folder.name)
        self.task.moveToThread(self.worker)
        self.queued.connect(self.task.execute, Qt.ConnectionType.QueuedConnection)
        self.task.done.connect(self.finished)
        self.worker.finished.connect(self.task.deleteLater)
        self.worker.start()

    @Slot(int, str, "QVariantMap")
    def request(self, key, op, args):
        self.queued.emit(key, op, args)

    def close(self):
        self.worker.quit()
        self.worker.wait()
        self.folder.cleanup()


class Worker(QObject):
    done = Signal(int, "QVariantMap")

    def __init__(self, service, folder):
        super().__init__()
        self.s = service
        self.folder = folder

    @Slot(int, str, object)
    def execute(self, key, op, args):
        try:
            result = dispatch(self.s, op, args, self.folder)
            response = {"data": result, "ok": True}
        except (ValueError, PermissionError) as e:
            response = {
                "error": str(e),
                "expired": isinstance(e, PermissionError) and self.s._session is None,
            }
        except sqlite3.Error:
            response = {
                "error": "Не удалось обновить базу. Проверьте доступ к файлу и повторите попытку."
            }
        except OSError:
            response = {
                "error": "Не удалось отправить письмо. Проверьте настройки SMTP."
                if op in ("send", "request")
                else "Проверьте доступ к папке и закройте открытый файл."
            }
        except Exception:
            traceback.print_exc()
            response = {"error": "Действие не выполнено. Проверьте данные и повторите попытку."}
        self.done.emit(key, response)
