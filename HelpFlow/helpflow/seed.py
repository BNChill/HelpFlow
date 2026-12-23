import secrets
from datetime import datetime, timedelta, timezone

from .security import hash_password


# This value exists only in the running process and is never packaged.
DEMO_SECRET = secrets.token_urlsafe(32)


def refresh_demo_access(database):
    """Rotate credentials only for marked, unchanged sample accounts."""
    with database.connect() as db:
        db.execute("BEGIN IMMEDIATE")
        if not db.execute(
            "SELECT 1 FROM sqlite_master WHERE type='table' AND name='demo_quick_login'"
        ).fetchone():
            return
        rows = db.execute(
            "SELECT u.id FROM users u JOIN demo_quick_login q ON u.id=q.user_id "
            "WHERE u.password=q.previous_hash AND u.email=u.role || '@helpflow.test'"
        ).fetchall()
        for (uid,) in rows:
            encoded = hash_password(DEMO_SECRET)
            db.execute("UPDATE users SET password=? WHERE id=?", (encoded, uid))
            db.execute("UPDATE demo_quick_login SET previous_hash=? WHERE user_id=?", (encoded, uid))


def seed(database):
    with database.connect() as db:
        if db.execute("SELECT COUNT(*) FROM users").fetchone()[0]:
            return
        stamp = datetime.now(timezone.utc)
        for name, address, role in [
            ("Администратор демо", "admin@helpflow.test", "admin"),
            ("Инженер демо", "engineer@helpflow.test", "engineer"),
            ("Сотрудник демо", "employee@helpflow.test", "employee"),
        ]:
            db.execute(
                "INSERT INTO users(name,email,password,role,created) VALUES(?,?,?,?,?)",
                (name, address, hash_password(DEMO_SECRET), role, stamp.isoformat()),
            )
        db.execute("CREATE TABLE IF NOT EXISTS demo_quick_login(user_id INTEGER PRIMARY KEY REFERENCES users(id) ON DELETE CASCADE, previous_hash TEXT NOT NULL)")
        db.execute("INSERT INTO demo_quick_login SELECT id,password FROM users")
        cases = [
            (
                "Принтер не печатает",
                "Бумага застряла в принтере на втором этаже.",
                "Оборудование",
                3,
                2,
                "Новая",
            ),
            (
                "Нет интернета в офисе",
                "Wi-Fi и проводное соединение недоступны у всего отдела.",
                "Сеть",
                5,
                5,
                "В работе",
            ),
            (
                "Нужен доступ к папке",
                "Новому сотруднику нужны права на папку проекта.",
                "Доступ",
                2,
                1,
                "Новая",
            ),
            ("Ошибка Excel", "Программа зависает при открытии таблицы.", "ПО", 3, 2, "Решена"),
            ("Не включается монитор", "Экран не показывает изображение.", "Оборудование", 4, 1, "Новая"),
            (
                "Сброс пароля",
                "Пользователь забыл пароль корпоративного аккаунта.",
                "Доступ",
                3,
                1,
                "Закрыта",
            ),
            ("Обновить приложение", "Требуется новая версия программы для работы.", "ПО", 1, 3, "Новая"),
            ("Низкая скорость Wi-Fi", "Соединение медленное в переговорной.", "Сеть", 2, 3, "В работе"),
        ]
        for i, (title, description, category, urgency, impact, status) in enumerate(cases):
            created = (stamp - timedelta(hours=8 + i * 9)).isoformat()
            closed = (
                (stamp - timedelta(hours=i)).isoformat() if status in ("Решена", "Закрыта") else None
            )
            tid = db.execute(
                "INSERT INTO tickets(title,description,category,status,urgency,impact,owner_id,assignee_id,resolution,created,updated,closed) VALUES(?,?,?,?,?,?,?,?,?,?,?,?)",
                (
                    title,
                    description,
                    category,
                    status,
                    urgency,
                    impact,
                    3,
                    2 if status != "Новая" else None,
                    "Проблема устранена, сотрудник подтвердил результат." if closed else "",
                    created,
                    stamp.isoformat(),
                    closed,
                ),
            ).lastrowid
            db.execute(
                "INSERT INTO history(actor_id,ticket_id,action,detail,created) VALUES(?,?,?,?,?)",
                (3, tid, "Создание демо-заявки", title, created),
            )


def align_demo_dates(database):
    with database.connect() as db:
        db.execute("BEGIN IMMEDIATE")
        if not db.execute(
            "SELECT 1 FROM sqlite_master WHERE type='table' AND name='demo_start'"
        ).fetchone():
            return
        marker = db.execute("SELECT stamp FROM demo_start").fetchone()
        if marker:
            delta = datetime.now(timezone.utc) - datetime.fromisoformat(marker[0])

            def shift(value):
                if not value:
                    return None
                return (datetime.fromisoformat(value) + delta).isoformat(timespec="seconds")

            db.create_function("shift", 1, shift)
            db.execute("UPDATE users SET created=shift(created)")
            db.execute(
                "UPDATE tickets SET created=shift(created),updated=shift(updated),closed=shift(closed)"
            )
            db.execute("UPDATE history SET created=shift(created)")
            db.execute("DELETE FROM demo_start")
