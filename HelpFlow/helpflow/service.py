import secrets
import sqlite3
import time
from datetime import datetime, timezone

from .analysis import Similarity
from .decision import rank
from .mailer import Mailer
from .ml import Classifier
from .security import email, hash_password, password, verify

CATEGORIES = ("Оборудование", "ПО", "Сеть", "Доступ")
STATUSES = ("Новая", "В работе", "Решена", "Закрыта")
ROLES = {"employee": "Сотрудник", "engineer": "IT-инженер", "admin": "Администратор"}


def now():
    return datetime.now(timezone.utc).isoformat(timespec="microseconds")


def text(value, label, maximum=5000, minimum=1):
    value = str(value).strip()
    if not minimum <= len(value) <= maximum:
        raise ValueError(f"{label}: от {minimum} до {maximum} символов")
    return value


class Service:
    def __init__(self, database, mailer=None):
        self.db = database
        self.mailer = mailer or Mailer()
        self.model = Classifier()
        self._session = None
        self._failures = {}
        self._index_key = None
        self._index = None

    def _log(self, db, action, detail="", ticket_id=None, actor=None):
        db.execute(
            "INSERT INTO history(actor_id,ticket_id,action,detail,created) VALUES(?,?,?,?,?)",
            (actor if actor is not None else self._session, ticket_id, action, detail, now()),
        )

    def similar(self, value, exclude=None):
        user = self.current()
        with self.db.connect() as db:
            db.execute("BEGIN")
            marker = db.execute("SELECT max(id) FROM history WHERE ticket_id IS NOT NULL").fetchone()[0]
            key = (user["id"], user["role"], marker)
            if key != self._index_key:
                clause, params = (
                    (" WHERE owner_id=?", (user["id"],)) if user["role"] == "employee" else ("", ())
                )
                records = db.execute(
                    "SELECT id,title,description,status,resolution FROM tickets" + clause, params
                )
                self._index = Similarity(records)
                self._index_key = key
        return self._index.search(value, exclude, limit=4)

    def current(self, roles=None):
        with self.db.connect() as db:
            user = db.execute(
                "SELECT id,name,email,role,active FROM users WHERE id=?", (self._session,)
            ).fetchone()
        if not user or not user["active"]:
            self._session = None
            raise PermissionError("Войдите в аккаунт")
        if roles and user["role"] not in roles:
            raise PermissionError("Недостаточно прав")
        return dict(user)

    def register(self, name, address, secret, confirmation):
        name, address = text(name, "Имя", 100, 2), email(address)
        password(secret)
        if secret != confirmation:
            raise ValueError("Пароли не совпадают")
        encoded = hash_password(secret)
        with self.db.connect() as db:
            db.execute("BEGIN IMMEDIATE")
            role = "employee" if db.execute("SELECT 1 FROM users LIMIT 1").fetchone() else "admin"
            try:
                uid = db.execute(
                    "INSERT INTO users(name,email,password,role,created) VALUES(?,?,?,?,?)",
                    (name, address, encoded, role, now()),
                ).lastrowid
            except sqlite3.IntegrityError:
                raise ValueError("Эта почта уже зарегистрирована") from None
            self._log(db, "Регистрация", actor=uid)
        return uid

    def login(self, address, secret):
        self._session = None
        address = email(address)
        attempts, until = self._failures.get(address, (0, 0))
        if time.time() < until:
            raise ValueError("Слишком много попыток. Повторите через минуту.")
        with self.db.connect() as db:
            user = db.execute("SELECT * FROM users WHERE email=?", (address,)).fetchone()
            if not user or not user["active"] or not verify(secret, user["password"]):
                attempts += 1
                self._failures[address] = (attempts, time.time() + 60 if attempts >= 5 else 0)
                raise ValueError("Неверная почта или пароль")
            self._session = user["id"]
            self._failures.pop(address, None)
            self._log(db, "Вход")
        return self.current()

    def logout(self):
        try:
            if self._session:
                with self.db.connect() as db:
                    self._log(db, "Выход")
        finally:
            self._session = None
            self._index = self._index_key = None

    def profile(self, name, address):
        user = self.current()
        name, address = text(name, "Имя", 100, 2), email(address)
        with self.db.connect() as db:
            try:
                db.execute("UPDATE users SET name=?,email=? WHERE id=?", (name, address, user["id"]))
            except sqlite3.IntegrityError:
                raise ValueError("Эта почта уже занята") from None
            db.execute("DELETE FROM resets WHERE user_id=?", (user["id"],))
            self._log(db, "Изменение профиля")

    def change_password(self, old, new, confirmation):
        user = self.current()
        password(new)
        if new != confirmation:
            raise ValueError("Пароли не совпадают")
        with self.db.connect() as db:
            encoded = db.execute("SELECT password FROM users WHERE id=?", (user["id"],)).fetchone()[0]
            if not verify(old, encoded):
                raise ValueError("Старый пароль неверен")
            db.execute("UPDATE users SET password=? WHERE id=?", (hash_password(new), user["id"]))
            db.execute("DELETE FROM resets WHERE user_id=?", (user["id"],))
            self._log(db, "Смена пароля")

    def request_reset(self, address):
        address = email(address)
        with self.db.connect() as db:
            user = db.execute("SELECT id FROM users WHERE email=? AND active=1", (address,)).fetchone()
            if not user:
                return
            existing = db.execute("SELECT expires FROM resets WHERE user_id=?", (user["id"],)).fetchone()
            if existing and existing["expires"] > time.time() + 540:
                raise ValueError("Новый код можно запросить через минуту")
            code = f"{secrets.randbelow(1000000):06}"
            self.mailer.send(
                address,
                "HelpFlow — восстановление пароля",
                f"Код: {code}. Срок действия 10 минут. Никому его не сообщайте.",
            )
            db.execute(
                "INSERT OR REPLACE INTO resets(user_id,digest,expires,attempts) VALUES(?,?,?,0)",
                (user["id"], hash_password(code), time.time() + 600),
            )
            self._log(db, "Запрос восстановления", actor=user["id"])

    def reset_password(self, address, code, new, confirmation):
        address = email(address)
        password(new)
        if new != confirmation:
            raise ValueError("Пароли не совпадают")
        valid = False
        with self.db.connect() as db:
            db.execute("BEGIN IMMEDIATE")
            row = db.execute(
                "SELECT r.* FROM resets r JOIN users u ON u.id=r.user_id WHERE u.email=? AND u.active=1",
                (address,),
            ).fetchone()
            if row and row["expires"] >= time.time() and row["attempts"] < 5:
                valid = verify(code.strip(), row["digest"])
                if valid:
                    db.execute(
                        "UPDATE users SET password=? WHERE id=?", (hash_password(new), row["user_id"])
                    )
                    db.execute("DELETE FROM resets WHERE user_id=?", (row["user_id"],))
                    self._log(db, "Восстановление пароля", actor=row["user_id"])
                else:
                    db.execute(
                        "UPDATE resets SET attempts=attempts+1 WHERE user_id=?", (row["user_id"],)
                    )
        if not valid:
            raise ValueError("Код неверен, истёк или исчерпаны 5 попыток")
        self._session = None

    def users(self):
        self.current(("admin", "engineer"))
        with self.db.connect() as db:
            return [
                dict(r) for r in db.execute("SELECT id,name,email,role,active FROM users ORDER BY name")
            ]

    def set_user(self, uid, role, active):
        actor = self.current(("admin",))
        if role not in ROLES or active not in (0, 1):
            raise ValueError("Неверная роль или состояние")
        if uid == actor["id"]:
            raise ValueError("Свою роль и блокировку менять нельзя")
        with self.db.connect() as db:
            if not db.execute("SELECT id FROM users WHERE id=?", (uid,)).fetchone():
                raise ValueError("Пользователь не найден")
            db.execute("UPDATE users SET role=?,active=? WHERE id=?", (role, active, uid))
            self._log(db, "Управление пользователем", f"id={uid}; роль={role}; активен={active}")

    def tickets(self, query="", category="", status="", sort="created", tid=None, page=None, mine=False):
        user = self.current()
        conditions, params = [], []
        if user["role"] == "employee":
            conditions.append("t.owner_id=?")
            params.append(user["id"])
        if tid is not None:
            conditions.append("t.id=?")
            params.append(tid)
        if mine:
            conditions.append("t.assignee_id=?")
            params.append(user["id"])
        if query.strip():
            query = query.strip()
            conditions.append(
                "(instr(fold(t.title),fold(?)) OR instr(fold(t.description),fold(?)) OR CAST(t.id AS TEXT)=? OR instr(fold(u.name),fold(?)) OR instr(fold(a.name),fold(?)))"
            )
            params += [query, query, query.lstrip("#").lstrip("0"), query, query]
        if category:
            conditions.append("t.category=?")
            params.append(category)
        if status:
            if status in ("Открытые", "Завершённые"):
                conditions.append("t.status IN (?,?)")
                params.extend(STATUSES[:2] if status == "Открытые" else STATUSES[2:])
            else:
                conditions.append("t.status=?")
                params.append(status)
        order = {
            "created": "t.created DESC,t.id DESC",
            "urgency": "t.urgency DESC,t.id",
            "title": "fold(t.title),t.id",
            "updated": "t.updated DESC,t.id DESC",
            "oldest": "t.created,t.id",
        }.get(sort)
        if not order:
            raise ValueError("Неверная сортировка")
        sql = "SELECT t.*,u.name AS owner,a.name AS assignee FROM tickets t JOIN users u ON u.id=t.owner_id LEFT JOIN users a ON a.id=t.assignee_id"
        if conditions:
            sql += " WHERE " + " AND ".join(conditions)
        with self.db.connect() as db:
            if page is not None:
                db.execute("BEGIN")
                total = db.execute("SELECT count(*) FROM (" + sql + ")", params).fetchone()[0]
                page = min(max(0, int(page)), max(0, (total - 1) // 40))
                rows = db.execute(
                    sql + " ORDER BY " + order + " LIMIT 40 OFFSET ?", [*params, page * 40]
                )
                return {"rows": [dict(r) for r in rows], "total": total, "page": page}
            return [dict(r) for r in db.execute(sql + " ORDER BY " + order, params)]

    def ticket(self, tid):
        found = next(iter(self.tickets(tid=tid)), None)
        if not found:
            raise PermissionError("Заявка недоступна")
        return found

    def save_ticket(
        self,
        title,
        description,
        category,
        urgency,
        impact,
        tid=None,
        status="Новая",
        assignee_id=None,
        resolution="",
        expected=None,
    ):
        user = self.current()
        title, description = text(title, "Тема", 160, 3), text(description, "Описание", 5000, 5)
        resolution = str(resolution).strip()
        if len(resolution) > 5000:
            raise ValueError("Решение: максимум 5000 символов")
        if category not in CATEGORIES or status not in STATUSES:
            raise ValueError("Неверная категория или статус")
        if (
            type(urgency) is not int
            or type(impact) is not int
            or not 1 <= urgency <= 5
            or not 1 <= impact <= 5
        ):
            raise ValueError("Срочность и масштаб: целые числа от 1 до 5")
        old = self.ticket(tid) if tid is not None else None
        if old and expected is not None and old["updated"] != expected:
            raise ValueError("Заявку уже изменили. Снова откройте её из реестра.")
        if user["role"] == "employee":
            if old and old["status"] != "Новая":
                raise PermissionError("Редактировать можно только свою новую заявку")
            if status != "Новая" or assignee_id is not None or resolution:
                raise PermissionError("Обработку заявки выполняет инженер")
        if status in ("Решена", "Закрыта") and len(resolution) < 5:
            raise ValueError("Укажите решение, минимум 5 символов")
        if status == "В работе" and assignee_id is None:
            raise ValueError("Назначьте инженера для работы")
        with self.db.connect() as db:
            db.execute("BEGIN IMMEDIATE")
            if old:
                current = db.execute("SELECT * FROM tickets WHERE id=?", (tid,)).fetchone()
                if not current or any(old[k] != current[k] for k in current.keys()):
                    raise ValueError("Заявка уже изменилась. Откройте её заново.")
            if assignee_id is not None:
                target = db.execute(
                    "SELECT id FROM users WHERE id=? AND active=1 AND role IN ('engineer','admin')",
                    (assignee_id,),
                ).fetchone()
                if not target:
                    raise ValueError("Исполнитель должен быть активным инженером или администратором")
            stamp = datetime.now(timezone.utc).isoformat(timespec="microseconds")
            closed = (
                (old["closed"] if old and old["closed"] else stamp)
                if status in ("Решена", "Закрыта")
                else None
            )
            if old:
                db.execute(
                    "UPDATE tickets SET title=?,description=?,category=?,urgency=?,impact=?,status=?,assignee_id=?,resolution=?,updated=?,closed=? WHERE id=?",
                    (
                        title,
                        description,
                        category,
                        urgency,
                        impact,
                        status,
                        assignee_id,
                        resolution,
                        stamp,
                        closed,
                        tid,
                    ),
                )
            else:
                tid = db.execute(
                    "SELECT max(coalesce((SELECT max(id) FROM tickets),0),coalesce((SELECT max(ticket_id) FROM history),0))+1"
                ).fetchone()[0]
                db.execute(
                    "INSERT INTO tickets(id,title,description,category,urgency,impact,status,owner_id,assignee_id,resolution,created,updated,closed) VALUES(?,?,?,?,?,?,?,?,?,?,?,?,?)",
                    (
                        tid,
                        title,
                        description,
                        category,
                        urgency,
                        impact,
                        status,
                        user["id"],
                        assignee_id,
                        resolution,
                        stamp,
                        stamp,
                        closed,
                    ),
                )
            self._log(
                db,
                "Изменение заявки" if old else "Создание заявки",
                f"{title}; {category}; {status}",
                tid,
            )
        return tid

    def delete_ticket(self, tid):
        self.current(("admin",))
        ticket = self.ticket(tid)
        with self.db.connect() as db:
            db.execute("DELETE FROM tickets WHERE id=?", (tid,))
            self._log(db, "Удаление заявки", ticket["title"], tid)

    def history(self, query="", action=""):
        user = self.current()
        sql = "SELECT h.*,u.name AS actor FROM history h LEFT JOIN users u ON u.id=h.actor_id WHERE (instr(fold(h.action),fold(?)) OR instr(fold(h.detail),fold(?)) OR instr(fold(u.name),fold(?)) OR CAST(h.ticket_id AS TEXT)=?)"
        params = [query, query, query, query.lstrip("#")]
        if action:
            sql += " AND h.action=?"
            params.append(action)
        if user["role"] == "employee":
            sql += " AND (h.actor_id=? OR h.ticket_id IN (SELECT id FROM tickets WHERE owner_id=?))"
            params += [user["id"], user["id"]]
        with self.db.connect() as db:
            return [dict(r) for r in db.execute(sql + " ORDER BY h.id DESC LIMIT 1000", params)]

    def analyze(self, value, exclude=None):
        self.current()
        value = text(value, "Текст для ИИ", 5161, 3)
        result = self.model.predict(value)
        result["similar"] = self.similar(value, exclude)
        result["size"] = self.model.size
        with self.db.connect() as db:
            self._log(
                db,
                "ИИ-классификация",
                f"{value[:130]} → {result['category'] or 'нет категории'} ({result['confidence']:.0%}). Похожие: {', '.join('#' + str(t['id']) for t in result['similar']) or 'нет'}",
            )
        return result

    def ranking(self, weights=(0.45, 0.35, 0.20)):
        results = rank(self.tickets(), weights)
        with self.db.connect() as db:
            self._log(
                db,
                "Сравнение вариантов",
                "Веса "
                + " / ".join(f"{w:.0%}" for w in weights)
                + (
                    f" · Первая #{results[0]['id']} · {results[0]['score']:.3f}"
                    if results
                    else " · Нет заявок"
                ),
            )
        return results

    def analytics(self, rows=None):
        rows = self.tickets() if rows is None else rows
        categories = {c: sum(t["category"] == c for t in rows) for c in CATEGORIES}
        statuses = {s: sum(t["status"] == s for t in rows) for s in STATUSES}
        durations = [
            (datetime.fromisoformat(t["closed"]) - datetime.fromisoformat(t["created"])).total_seconds()
            / 3600
            for t in rows
            if t["closed"]
        ]
        return {
            "total": len(rows),
            "open": statuses["Новая"] + statuses["В работе"],
            "resolved": statuses["Решена"] + statuses["Закрыта"],
            "average_hours": sum(durations) / len(durations) if durations else None,
            "categories": categories,
            "statuses": statuses,
        }

    def report_data(self, weights=(0.45, 0.35, 0.2)):
        user = self.current()
        rows = self.tickets()
        return {
            "user": user,
            "analytics": self.analytics(rows),
            "ranking": rank(rows, weights),
            "weights": weights,
            "tickets": rows,
        }

    def send_report(self, recipient, path):
        self.current()
        self.mailer.send(recipient, "HelpFlow — отчёт", "Отчёт HelpFlow во вложении.", path)
        with self.db.connect() as db:
            self._log(db, "Отправка отчёта", email(recipient))
