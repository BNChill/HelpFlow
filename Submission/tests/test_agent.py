"""Offline tests. Network transport is supplied by the test."""
import json
from pathlib import Path
import sys
from unittest.mock import patch
import shutil
import pytest

ROOT = Path(__file__).resolve().parents[2] / "HelpFlow"
sys.path.insert(0, str(ROOT))
from helpflow.agent import Agent, gemini_post, MODEL
from helpflow.database import Database
from helpflow.service import Service
from helpflow.seed import DEMO_SECRET, refresh_demo_access
from helpflow.seed import align_demo_dates

W = (0.45, 0.35, 0.20)
FAKE = "not-a-real-key-for-test"


@pytest.fixture
def service(tmp_path):
    db = Database(Path(shutil.copy(ROOT / "data/demo.sqlite3", tmp_path / "case.db")))
    align_demo_dates(db)
    refresh_demo_access(db)
    s = Service(db)
    s.login("engineer@helpflow.test", DEMO_SECRET)
    return s


def candidate(*parts):
    return {"candidates": [{"content": {"role": "model", "parts": list(parts)}}]}


def test_choice(service):
    assert "№ 49 " in Agent(service,"Кто первый?", W).run()["answer"]
    assert "№ 18 " in Agent(service,"Очередь", (.3,.3,.4)).run()["answer"]


def test_local_cases(service):
    a = Agent(service, "Принтер зажевал бумагу и закончился тонер", W)
    result = a.run()
    assert "№ 29" in result["answer"]
    assert result["steps"] == ["Категория", "Поиск совпадений"]


def test_permissions(service):
    service.logout()
    with pytest.raises(PermissionError):
        Agent(service, "Очередь", W)
    user = service.login("employee@helpflow.test", DEMO_SECRET)
    a = Agent(service, "Очередь", W)
    assert a.use("queue_summary")["total"] == 20
    for row in a.use("rank_queue")["top"]:
        assert service.ticket(row["id"])["owner_id"] == user["id"]
    service.logout()
    with pytest.raises(PermissionError):
        a.use("rank_queue")


def test_no_consent_and_no_key(service, monkeypatch):
    monkeypatch.delenv("GEMINI_API_KEY", raising=False)
    a = Agent(service, "Очередь", W, lambda *_: pytest.fail("unexpected network"))
    with pytest.raises(ValueError, match="Подтвердите"):
        a.run("gemini",FAKE)
    with pytest.raises(ValueError, match="ключ"):
        a.run("gemini","",True)


def test_protocol(service):
    calls = []
    def send(key, payload, timeout):
        calls.append(payload)
        assert key == FAKE and timeout > 0
        if len(calls) == 1:
            return candidate(
                {"functionCall":{"name":"queue_summary","args":{},"id":"c1"},"thoughtSignature":"first"},
                {"functionCall":{"name":"rank_queue","args":{},"id":"c2"}})
        return candidate({"text":"Сначала № 49."})
    q = "Какая очередь? student@example.org пароль=private"
    result = Agent(service,q,W,send).run("gemini",FAKE,True)
    assert result["engine"] == MODEL and result["answer"] == "Сначала № 49."
    items = calls[1]["contents"]
    assert items[1]["parts"][0]["thoughtSignature"] == "first"
    a,b = [p["functionResponse"] for p in items[-1]["parts"]]
    assert a["id"] == "c1" and a["response"]["result"]["total"] == 54
    assert b["response"]["result"]["top"][0]["id"] == 49
    dump = json.dumps([calls, [item["detail"] for item in service.history(action="Запрос к агенту")]],ensure_ascii=False)
    assert all(v not in dump for v in [FAKE,"student@example.org","private","Пропадает интернет в офисе","Данияр Омар"])
    assert service.history(action="Запрос к агенту")


def test_deny_unknown_action(service):
    def send(*args):
        return candidate({"functionCall":{"name":"delete_ticket","args":{}}})
    with pytest.raises(ValueError, match="недоступен"):
        Agent(service,"Очередь",W,send).run("gemini",FAKE,True)
    assert service.analytics()["total"] == 54


def test_stop_repeated_calls(service):
    calls = []
    def loop(*args):
        calls.append(1)
        return candidate({"functionCall":{"name":"queue_summary","args":{}}})
    with pytest.raises(ValueError, match="четыре запроса"):
        Agent(service,"Очередь",W,loop).run("gemini",FAKE,True)
    assert len(calls) == 4


def test_quota_and_transport():
    with patch("helpflow.agent.http.client.HTTPSConnection") as conn:
        conn.return_value.getresponse.return_value.status = 429
        with pytest.raises(ValueError, match="квота"):
            gemini_post(FAKE,{},10)
        call = conn.return_value.request.call_args
        assert FAKE not in call.args[1] and call.kwargs["headers"]["x-goog-api-key"] == FAKE
        assert conn.return_value.close.called


def test_reject_without_observations(service):
    with pytest.raises(ValueError):
        Agent(service,"Очередь",W,lambda *_:candidate({"text":"Успех"})).run("gemini",FAKE,True)
