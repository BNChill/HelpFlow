import os
import sys
import time
from pathlib import Path
import shutil
import pytest

sys.path.insert(0, str(Path(__file__).resolve().parents[2] / "HelpFlow"))
os.environ.setdefault("QT_QPA_PLATFORM", "offscreen")
os.environ.setdefault("QT_QUICK_BACKEND", "software")
from PySide6.QtCore import Qt, QUrl
from PySide6.QtQml import QQmlExpression
from PySide6.QtQuick import QQuickWindow
from PySide6.QtTest import QTest
from PySide6.QtWidgets import QApplication
from main import ROOT, configure, launch
from helpflow.database import Database
from helpflow.service import Service
from helpflow.seed import DEMO_SECRET, refresh_demo_access
from helpflow.ui import dispatch


class Screen:
    def __init__(self, s, app):
        self.app = app
        self.engine, self.bridge = launch(s, True)
        self.w = self.engine.rootObjects()[0]
        assert isinstance(self.w, QQuickWindow)
        self.w.resize(1320, 866)
        self.wait(150)

    def wait(self, ms=320):
        end = time.monotonic() + ms / 1000
        while time.monotonic() < end:
            self.app.processEvents()
            time.sleep(0.008)
        self.app.processEvents()

    def script(self, code):
        expr = QQmlExpression(self.engine.contextForObject(self.w), self.w, code)
        value = expr.evaluate()[0]
        assert not expr.hasError(), expr.error().toString()
        return value

    def ready(self):
        end = time.monotonic() + 8
        self.wait(50)
        while self.script("busy") and time.monotonic() < end:
            self.wait(20)
        assert not self.script("busy")
        self.wait(260)

    def find(self, k):
        def look(it):
            if it.objectName() == k and it.isVisible():
                return it
            for child in it.childItems():
                t = look(child)
                if t is not None:
                    return t

        widget = look(self.w.contentItem())
        assert widget is not None, k
        return widget

    def set(self, name, prop, value):
        assert self.find(name).setProperty(prop, value)

    def click(self, name):
        item = self.find(name)
        point = item.mapToScene(item.boundingRect().center()).toPoint()
        assert item.isEnabled()
        QTest.mouseClick(self.w, Qt.LeftButton, Qt.NoModifier, point)
        self.ready()

    def close(self):
        self.w.close()
        self.bridge.close()
        self.engine.deleteLater()
        self.app.processEvents()


@pytest.fixture
def sample(tmp_path):
    path = tmp_path / "demo.sqlite3"
    shutil.copy(ROOT / "data/demo.sqlite3", path)
    db = Database(path)
    refresh_demo_access(db)
    return Service(db)


@pytest.fixture
def ui(sample):
    app = QApplication.instance() or QApplication([])
    configure(app)
    v = Screen(sample, app)
    try:
        yield v
    finally:
        v.close()


@pytest.mark.parametrize("role", ["employee", "engineer", "admin"])
def test_ui_pages_and_ticket_dialog(ui, sample, role):
    ui.click("demo_" + role)
    assert sample.current()["role"] == role
    for page in ["Overview", "Tickets", "Assistant", "Priority", "Reports", "History", "Profile"] + (
        ["Users"] if role == "admin" else []
    ):
        ui.click(page)
        assert ui.script("page") == page
        assert ui.script("!!current")
    ui.click("create")
    ui.set("ticketTitle", "text", "Wi-Fi пропал")
    ui.set("ticketText", "value", "Интернет не работает во всём офисе")
    ui.click("ticketAI")
    assert ui.script("editor.result.category") == "Сеть"
    ui.click("applyAI")
    assert ui.script("editor.values().category") == "Сеть"
    ui.click("saveTicket")
    assert not ui.script("editor.visible")
    assert sample.tickets("Wi-Fi пропал")[0]["category"] == "Сеть"
    ui.click("exit")
    assert ui.script("!user")
    with pytest.raises(PermissionError):
        sample.tickets()


def test_ui_auth_registration_profile_and_logout(ui, sample):
    ui.click("switchAuth")
    for k, v in [
        ("Name", "Мой профиль"),
        ("Email", "demo@example.com"),
        ("Password", "Example1234"),
        ("Repeat", "Example1234"),
    ]:
        ui.set("auth" + k, "text", v)
    ui.click("submitAuth")
    ui.set("authPassword", "text", "Example1234")
    ui.click("submitAuth")
    assert ui.script("user.role") == "employee"
    assert ui.script("current.stats.total") == 0
    ui.click("Profile")
    ui.set("profileName", "text", "Новое имя")
    ui.click("saveProfile")
    assert sample.current()["name"] == "Новое имя"
    ui.click("exit")
    ui.find("authPassword")


def test_ui_preview_and_analytics(ui):
    ui.click("demo_admin")
    ui.click("Reports")
    ui.click("preview")
    assert ui.script("current.pdf.pages") > 1
    ui.click("nextPage")
    assert ui.script("current.pdf.index") == 1
    QTest.keyClick(ui.w, Qt.Key_Escape)
    ui.wait()
    ui.click("Assistant")
    ui.set("inputAI", "value", "Принтер зажевал бумагу и закончился тонер")
    ui.click("analyze")
    assert ui.script("current.result.category") == "Оборудование"
    assert ui.script("current.result.similar.length") > 0


def test_ui_admin_delete_and_unsaved(ui, sample):
    ui.click("demo_admin")
    ui.script("ticket(1)")
    ui.ready()
    ui.set("ticketTitle", "text", "Другой текст")
    ui.script("editor.cancel()")
    ui.wait()
    assert ui.script("editor.discard")
    ui.click("confirmDiscard")
    assert sample.ticket(1)["title"] == "Принтер не печатает"
    ui.script("ticket(1)")
    ui.ready()
    ui.click("askDelete")
    ui.click("confirmDiscard")
    with pytest.raises(PermissionError):
        sample.ticket(1)


def test_ui_compact_and_open_preset(ui):
    ui.w.resize(920, 610)
    ui.click("demo_admin")
    ui.script('go("Tickets","Открытые")')
    ui.ready()
    assert ui.script("current.stats.total") > 0
    assert ui.script('current.stats.rows.every(t=>["В работе","Новая"].includes(t.status))')
    ui.click("Overview")
    ui.script('go("Tickets","Доступ")')
    ui.ready()
    assert ui.script('current.stats.rows.every(t=>t.category==="Доступ")')


def test_scope_search_audit_and_paging(sample):
    s = sample
    s.login("admin@helpflow.test", DEMO_SECRET)
    assert s.tickets("ПРИНТЕР")
    assert s.tickets("отчетам") == s.tickets("отчётам")
    assert s.tickets("#001")[0]["id"] == 1
    assert len(s.tickets(page=0)["rows"]) == 40
    assert len(s.tickets(page=1)["rows"]) == len(s.tickets()) - 40
    assert s.tickets(query="%") == []
    assert s.tickets(status="Открытые", page=0)["total"] == s.analytics()["open"]
    assert s.tickets(status="Завершённые", page=0)["total"] == s.analytics()["resolved"]
    assert s.analyze("Принтер зажевал бумагу")["similar"]
    s.register("Без заявок", "no@example.com", "AnotherPass123", "AnotherPass123")
    s.login("no@example.com", "AnotherPass123")
    assert not s.analyze("Принтер зажевал бумагу")["similar"]
    new = s.save_ticket("Принтер зажевал бумагу", "Сбой печати", "Оборудование", 3, 3)
    assert s.analyze("Принтер зажевал бумагу")["similar"][0]["id"] == new
    assert s.history("ПРИНТЕР", action="ИИ-классификация")


def test_delete_and_stale(sample):
    s = sample
    s.login("admin@helpflow.test", DEMO_SECRET)
    old = s.tickets()[0]
    row = ("Проверка", "Работа с базой", "ПО", 2, 3)
    s.save_ticket(*row, tid=old["id"])
    with pytest.raises(ValueError):
        s.save_ticket(*row, tid=old["id"], expected=old["updated"])
    s.delete_ticket(old["id"])
    assert s.save_ticket(*row) > old["id"]


def test_exports_without_dialog(sample, tmp_path):
    s = sample
    s.login("admin@helpflow.test", DEMO_SECRET)
    app = QApplication.instance() or QApplication([])
    configure(app)
    s.save_ticket("=TEST()", "Описание формулы", "ПО", 1, 2)
    for csv in (True, False):
        p = {
            "url": QUrl.fromLocalFile(str(tmp_path / "Отчёт")).toString(),
            "weights": [0.5, 0.3, 0.2],
            "csv": csv,
        }
        dest = Path(dispatch(s, "export", p, tmp_path))
        assert dest.is_file()
        if csv:
            assert "'=TEST()" in dest.read_text("utf-8-sig")
        else:
            assert dest.read_bytes().startswith(b"%PDF")
    assert s.history(action="Экспорт отчёта")


def test_agent_panel(ui):
    ui.click("demo_engineer")
    ui.click("Assistant")
    ui.click("agentTab")
    ui.set("agentQuestion","value","Что взять первым?")
    ui.click("askAgent")
    assert "18 из 54" in ui.find("agentOutput").property("text")
    ui.set("provider","currentIndex",1)
    ui.wait()
    assert not ui.find("askAgent").isEnabled()
    ui.set("agentKey","text","fake-test-value")
    ui.set("agentConsent","checked",True)
    assert ui.find("askAgent").isEnabled()
    ui.set("provider","currentIndex",0)
    ui.set("provider","currentIndex",1)
    assert not ui.find("agentKey").property("text")
    assert not ui.find("agentConsent").property("checked")


def test_agent_panel_gemini_round_trip(ui):
    from unittest.mock import patch
    import json
    def reply(part):
        return json.dumps({"candidates":[{"content":{"role":"model","parts":[part]}}]}).encode()
    ui.click("demo_engineer")
    ui.click("Assistant")
    ui.click("agentTab")
    ui.set("provider","currentIndex",1)
    ui.set("agentQuestion","value","Сколько открытых заявок?")
    ui.set("agentKey","text","test-simulated-agent")
    ui.set("agentConsent","checked",True)
    with patch("helpflow.agent.http.client.HTTPSConnection") as c:
        response = c.return_value.getresponse.return_value
        response.status = 200
        response.read.side_effect = [reply({"functionCall":{"name":"queue_summary","args":{}}}),reply({"text":"В очереди 18 заявок."})]
        ui.click("askAgent")
        assert c.return_value.request.call_count == 2
        assert json.loads(c.return_value.request.call_args.kwargs["body"])["contents"][-1]["parts"][0]["functionResponse"]["response"]["result"]["open"] == 18
    assert "В очереди 18 заявок" in ui.find("agentOutput").property("text")
    assert not ui.find("agentKey").property("text")
    assert not ui.find("agentConsent").property("checked")
