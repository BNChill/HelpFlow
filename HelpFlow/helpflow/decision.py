import math
from datetime import datetime, timezone

WEIGHTS = (0.45, 0.35, 0.20)


def rank(tickets, weights=WEIGHTS, now=None):
    if (
        len(weights) != 3
        or any(not math.isfinite(w) or w < 0 for w in weights)
        or abs(sum(weights) - 1) > 0.000001
    ):
        raise ValueError("Нужны три неотрицательных веса с суммой 1")
    now = now or datetime.now(timezone.utc)
    results = []
    for ticket in tickets:
        if ticket["status"] in ("Решена", "Закрыта"):
            continue
        hours = max(0, (now - datetime.fromisoformat(ticket["created"])).total_seconds() / 3600)
        values = (ticket["urgency"] / 5, ticket["impact"] / 5, min(hours / 72, 1))
        score = sum(w * v for w, v in zip(weights, values))
        results.append({**ticket, "hours": hours, "values": values, "score": score})
    return sorted(results, key=lambda r: (-r["score"], r["created"], r["id"]))
