import hashlib
import os
import re
import sys
import time
from datetime import datetime, timezone, timedelta
from pathlib import Path
from unittest.mock import patch, MagicMock
import pytest

BASE = Path(__file__).resolve().parents[2]
ROOT = next(p for p in (BASE / "HelpFlow", BASE / "outputs" / "HelpFlow") if p.is_dir())
sys.path.insert(0, str(ROOT))
os.environ.setdefault("QT_QPA_PLATFORM", "offscreen")
os.environ.setdefault("QT_QUICK_BACKEND", "software")
from helpflow.database import Database
from helpflow.service import Service
from helpflow.seed import DEMO_SECRET
from helpflow.decision import rank
from helpflow.security import hash_password, verify
from helpflow.mailer import Mailer
from helpflow.ml import Classifier
from helpflow.seed import seed


class FakeMail:
    def __init__(self):
        self.messages = []

    def send(self, *args):
        self.messages.append(args)


@pytest.fixture
def s(tmp_path):
    svc = Service(Database(tmp_path / "test.db"), FakeMail())
    seed(svc.db)
    return svc


def login(s, role="employee"):
    return s.login(f"{role}@helpflow.test", DEMO_SECRET)


def create(s, title="Новая проблема"):
    return s.save_ticket(title, "Подробное описание проблемы", "Сеть", 3, 4)


def test_password_hash():
    first, second = hash_password("LongSecret123"), hash_password("LongSecret123")
    assert first != second
    assert verify("LongSecret123", first)
    assert not verify("wrong", first)
    assert not verify("wrong", "broken")


def test_registration(s):
    uid = s.register("Новый сотрудник", "New@Example.com", "StrongPass123", "StrongPass123")
    assert s.login("new@example.com", "StrongPass123")["id"] == uid
    assert s.current()["role"] == "employee"
    with pytest.raises(ValueError):
        s.register("Дубликат", "NEW@example.com", "StrongPass123", "StrongPass123")


def test_first_account_bootstrap(tmp_path):
    svc = Service(Database(tmp_path / "fresh.db"))
    svc.register("Первый админ", "first@example.com", "Password123", "Password123")
    assert svc.login("first@example.com", "Password123")["role"] == "admin"
    svc.register("Второй сотрудник", "second@example.com", "Password123", "Password123")
    assert svc.login("second@example.com", "Password123")["role"] == "employee"


def test_concurrent_bootstrap_only_one_admin(tmp_path):
    from concurrent.futures import ThreadPoolExecutor

    db = Database(tmp_path / "concurrent.db")

    def register(i):
        return Service(db).register(
            f"Пользователь {i}", f"user{i}@example.com", "Password123", "Password123"
        )

    with ThreadPoolExecutor(max_workers=2) as pool:
        ids = list(pool.map(register, (1, 2)))
    assert len(set(ids)) == 2
    with db.connect() as connection:
        assert connection.execute("SELECT COUNT(*) FROM users WHERE role='admin'").fetchone()[0] == 1


def test_failed_login_clears_previous_session(s):
    login(s, "admin")
    with pytest.raises(ValueError):
        s.login("employee@helpflow.test", "wrong")
    with pytest.raises(PermissionError):
        s.tickets()


@pytest.mark.parametrize(
    "name,address,pw,repeat",
    [
        ("", "a@b.com", "Password123", "Password123"),
        ("Имя", "bad", "Password123", "Password123"),
        ("Имя", "a@b.com", "short", "short"),
        ("Имя", "a@b.com", "Password123", "Other12345"),
    ],
)
def test_invalid_registration(s, name, address, pw, repeat):
    with pytest.raises(ValueError):
        s.register(name, address, pw, repeat)


def test_login_logout_and_guard(s):
    with pytest.raises(PermissionError):
        s.tickets()
    with pytest.raises(ValueError):
        s.login("employee@helpflow.test", "bad")
    login(s)
    assert s.tickets()
    s.logout()
    with pytest.raises(PermissionError):
        s.analytics()


def test_login_rate_limit(s):
    for i in range(5):
        with pytest.raises(ValueError):
            s.login("employee@helpflow.test", "bad")
    with pytest.raises(ValueError, match="Слишком много"):
        login(s)


def test_employee_isolation(s):
    login(s)
    tid = create(s)
    other = s.register("Другой сотрудник", "other@example.com", "Password123", "Password123")
    s.login("other@example.com", "Password123")
    assert s.tickets() == []
    with pytest.raises(PermissionError):
        s.ticket(tid)
    with pytest.raises(PermissionError):
        s.save_ticket("Чужая заявка", "Описание чужой заявки", "ПО", 3, 3, tid)
    assert s.analytics()["total"] == 0
    assert not any(h["ticket_id"] == tid for h in s.history())


def test_employee_cannot_process_or_delete(s):
    login(s)
    tid = create(s)
    with pytest.raises(PermissionError):
        s.save_ticket(
            "Тема заявки", "Описание заявки", "ПО", 3, 3, tid, "Решена", resolution="Всё исправлено"
        )
    with pytest.raises(PermissionError):
        s.delete_ticket(tid)
    with pytest.raises(PermissionError):
        s.users()


def test_engineer_processing(s):
    login(s)
    tid = create(s)
    login(s, "engineer")
    s.save_ticket("Тема заявки", "Описание заявки", "ПО", 4, 3, tid, "В работе", 2)
    s.save_ticket(
        "Тема заявки", "Описание заявки", "ПО", 4, 3, tid, "Решена", 2, "Установлено обновление"
    )
    assert s.ticket(tid)["closed"]
    login(s)
    with pytest.raises(PermissionError):
        s.save_ticket("Новая тема", "Описание заявки", "ПО", 3, 3, tid)


def test_admin_delete_keeps_audit(s):
    login(s, "admin")
    tid = create(s)
    s.delete_ticket(tid)
    assert any(h["action"] == "Удаление заявки" and h["ticket_id"] == tid for h in s.history())
    with pytest.raises(PermissionError):
        s.ticket(tid)


@pytest.mark.parametrize(
    "field,value",
    [
        ("title", ""),
        ("description", "x"),
        ("category", "wrong"),
        ("urgency", 0),
        ("impact", 6),
        ("urgency", 2.5),
        ("status", "wrong"),
    ],
)
def test_ticket_validation(s, field, value):
    login(s, "admin")
    data = dict(title="Тема заявки", description="Описание проблемы", category="ПО", urgency=3, impact=3)
    data[field] = value
    with pytest.raises(ValueError):
        s.save_ticket(**data)


def test_processing_validation(s):
    login(s, "admin")
    with pytest.raises(ValueError):
        s.save_ticket("Тема заявки", "Описание проблемы", "ПО", 3, 3, status="В работе")
    with pytest.raises(ValueError):
        s.save_ticket("Тема заявки", "Описание проблемы", "ПО", 3, 3, assignee_id=3)
    with pytest.raises(ValueError):
        s.save_ticket("Тема заявки", "Описание проблемы", "ПО", 3, 3, status="Решена")


def test_search_filters_sort(s):
    login(s, "admin")
    assert s.tickets("Excel")[0]["category"] == "ПО"
    assert all(r["category"] == "Сеть" for r in s.tickets(category="Сеть"))
    assert all(r["status"] == "Новая" for r in s.tickets(status="Новая"))
    assert s.tickets(sort="urgency")[0]["urgency"] == 5
    assert s.tickets("' OR 1=1 --") == []
    with pytest.raises(ValueError):
        s.tickets(sort="DROP TABLE users")


def test_profile_and_password(s):
    login(s)
    s.profile("Новое имя", "changed@example.com")
    assert s.current()["name"] == "Новое имя"
    with pytest.raises(ValueError):
        s.change_password("wrong", "NewPassword123", "NewPassword123")
    s.change_password(DEMO_SECRET, "NewPassword123", "NewPassword123")
    s.logout()
    assert s.login("changed@example.com", "NewPassword123")


def test_roles_and_disabled_access(s):
    login(s, "admin")
    with pytest.raises(ValueError):
        s.set_user(1, "employee", 1)
    s.set_user(3, "engineer", 1)
    login(s)
    assert s.current()["role"] == "engineer"
    login(s, "admin")
    s.set_user(3, "employee", 0)
    with pytest.raises(ValueError):
        login(s)


def test_reset_code_single_use(s):
    s.request_reset("employee@helpflow.test")
    code = re.search(r"Код: (\d{6})", s.mailer.messages[-1][2]).group(1)
    with s.db.connect() as db:
        row = db.execute("SELECT * FROM resets").fetchone()
        assert row["digest"] != code
    s.reset_password("employee@helpflow.test", code, "RestoredPass123", "RestoredPass123")
    s.login("employee@helpflow.test", "RestoredPass123")
    with pytest.raises(ValueError):
        s.reset_password("employee@helpflow.test", code, "RestoredPass456", "RestoredPass456")


def test_reset_expiry_and_limit(s):
    s.request_reset("employee@helpflow.test")
    with pytest.raises(ValueError, match="минуту"):
        s.request_reset("employee@helpflow.test")
    with s.db.connect() as db:
        db.execute(
            "UPDATE resets SET digest=?,expires=?",
            (hashlib.sha256(b"123456").hexdigest(), time.time() + 500),
        )
    for i in range(5):
        with pytest.raises(ValueError):
            s.reset_password("employee@helpflow.test", "000000", "RestoredPass123", "RestoredPass123")
    with pytest.raises(ValueError):
        s.reset_password("employee@helpflow.test", "123456", "RestoredPass123", "RestoredPass123")
    with s.db.connect() as db:
        db.execute("UPDATE resets SET attempts=0,expires=0")
    with pytest.raises(ValueError):
        s.reset_password("employee@helpflow.test", "123456", "RestoredPass123", "RestoredPass123")


def test_reset_unknown_account(s):
    s.request_reset("unknown@example.com")
    assert not s.mailer.messages


def test_analytics(s):
    login(s)
    a = s.analytics()
    assert a["total"] == 8 and a["open"] == 6 and a["resolved"] == 2
    assert sum(a["categories"].values()) == 8
    assert a["average_hours"] > 0


def test_rank_exact_and_tie():
    now = datetime(2026, 1, 4, tzinfo=timezone.utc)

    def row(i, u, impact, age, status="Новая"):
        return dict(
            id=i,
            urgency=u,
            impact=impact,
            created=(now - timedelta(hours=age)).isoformat(),
            status=status,
        )

    results = rank([row(1, 5, 5, 72), row(2, 1, 1, 0), row(3, 5, 5, 200, "Решена")], now=now)
    assert [r["id"] for r in results] == [1, 2]
    assert results[0]["score"] == pytest.approx(1)
    assert results[1]["score"] == pytest.approx(0.16)
    assert rank([row(2, 3, 3, 0), row(1, 3, 3, 0)], now=now)[0]["id"] == 1
    with pytest.raises(ValueError):
        rank([], (0.5, 0.5, 0.5))


@pytest.mark.parametrize(
    "text,expected",
    [
        ("Принтер зажевал бумагу и закончился тонер", "Оборудование"),
        ("Монитор мигает и экран погас", "Оборудование"),
        ("Клавиатура сломалась не работают кнопки", "Оборудование"),
        ("Word вылетает при открытии документа", "ПО"),
        ("Нужно установить обновление приложения", "ПО"),
        ("Excel зависает и выдает ошибку", "ПО"),
        ("Wi-Fi пропал интернет не работает", "Сеть"),
        ("Потеря пакетов и высокий пинг соединения", "Сеть"),
        ("Маршрутизатор отключился связь с сервером пропала", "Сеть"),
        ("Заблокирован аккаунт забыл пароль", "Доступ"),
        ("Нужны права на папку новому сотруднику", "Доступ"),
        ("Неверный логин ошибка авторизации", "Доступ"),
    ],
)
def test_ml_holdout(text, expected):
    assert Classifier().predict(text)["category"] == expected


def test_ml_unknown(s):
    login(s)
    r = s.analyze("абракадабра фырфырфыр")
    assert r["category"] is None and r["confidence"] == 0
    assert s.history()[0]["action"] == "ИИ-классификация"


def test_mail_tls_and_attachment(tmp_path):
    path = tmp_path / "report.pdf"
    path.write_bytes(b"%PDF-1.4 test")
    env = {
        "HELPFLOW_SMTP_HOST": "smtp.example.com",
        "HELPFLOW_SMTP_FROM": "sender@example.com",
        "HELPFLOW_SMTP_USER": "sender",
        "HELPFLOW_SMTP_PASSWORD": "secret",
        "HELPFLOW_SMTP_MODE": "starttls",
    }
    with patch.dict(os.environ, env), patch("helpflow.mailer.smtplib.SMTP") as factory:
        Mailer().send("target@example.com", "Тест", "Отчёт", path)
        server = factory.return_value.__enter__.return_value
        server.starttls.assert_called_once()
        server.login.assert_called_once_with("sender", "secret")
        msg = server.send_message.call_args.args[0]
        assert next(msg.iter_attachments()).get_payload(decode=True) == path.read_bytes()
    with patch.dict(os.environ, {}, clear=True), pytest.raises(ValueError, match="не настроена"):
        Mailer().send("target@example.com", "Тест", "Тест")


def test_db_integrity(s):
    with s.db.connect() as db:
        assert db.execute("PRAGMA integrity_check").fetchone()[0] == "ok"
        assert list(db.execute("PRAGMA foreign_key_check")) == []


@pytest.fixture(scope="session")
def app():
    from PySide6.QtWidgets import QApplication
    from main import configure

    app = QApplication.instance() or QApplication([])
    configure(app)
    return app


def test_pdf_cyrillic_and_scope(s, app, tmp_path):
    from helpflow.reports import export_pdf
    from pypdf import PdfReader

    login(s)
    target = tmp_path / "report.pdf"
    export_pdf(s.report_data(), target)
    pdf = PdfReader(str(target))
    content = "".join(p.extract_text() for p in pdf.pages)
    assert "HelpFlow" in content and "Принтер" in content
    s.register("Другой сотрудник", "empty@example.com", "Password123", "Password123")
    s.login("empty@example.com", "Password123")
    export_pdf(s.report_data(), target)
    assert "Принтер" not in "".join(p.extract_text() for p in PdfReader(str(target)).pages)


def test_pdf_multipage_and_escaping(s, app, tmp_path):
    from helpflow.reports import export_pdf, report_html
    from pypdf import PdfReader

    login(s, "admin")
    for i in range(70):
        create(s, f"Проверка PDF {i} <b>текст</b>")
    data = s.report_data()
    assert "&lt;b&gt;" in report_html(data)
    target = tmp_path / "many.pdf"
    export_pdf(data, target)
    reader = PdfReader(str(target))
    assert len(reader.pages) >= 2
    extracted = " ".join("".join(p.extract_text() for p in reader.pages).split())
    assert "Проверка PDF 69" in extracted and "Проверка PDF 0" in extracted


def test_mail_failure_does_not_claim_success(s):
    login(s)
    s.mailer.send = MagicMock(side_effect=OSError("SMTP недоступен"))
    with pytest.raises(OSError):
        s.send_report("target@example.com", "unused.pdf")
    assert not any(h["action"] == "Отправка отчёта" for h in s.history())


def test_database_reopen_persists(s):
    login(s)
    tid = create(s, "Сохраняется после перезапуска")
    reopened = Service(Database(s.db.path))
    login(reopened)
    assert reopened.ticket(tid)["title"] == "Сохраняется после перезапуска"
