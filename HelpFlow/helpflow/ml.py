import json
import math
import re
from collections import Counter, defaultdict
from pathlib import Path


def tokens(text):
    return re.findall(r"[а-яёa-z0-9]{3,}", text.lower())


class Classifier:
    def __init__(self, data_path=None):
        path = data_path or Path(__file__).parent.parent / "data" / "training.json"
        samples = json.loads(Path(path).read_text(encoding="utf-8"))
        self.counts = defaultdict(Counter)
        self.documents = Counter()
        self.vocab = set()
        for row in samples:
            words = tokens(row["text"])
            self.counts[row["category"]].update(words)
            self.documents[row["category"]] += 1
            self.vocab.update(words)
        self.size = len(samples)
        self.totals = {c: sum(v.values()) + len(self.vocab) for c, v in self.counts.items()}

    def predict(self, text):
        words = tokens(text)
        known = [w for w in words if w in self.vocab]
        if not known:
            return {
                "category": None,
                "confidence": 0,
                "evidence": [],
                "message": "Нет знакомых слов. Выберите категорию вручную.",
                "scores": {},
            }
        scores = {}
        for category, counts in self.counts.items():
            total = self.totals[category]
            scores[category] = math.log(self.documents[category] / self.size) + sum(
                math.log((counts[w] + 1) / total) for w in known
            )
        peak = max(scores.values())
        probabilities = {c: math.exp(s - peak) for c, s in scores.items()}
        norm = sum(probabilities.values())
        probabilities = {c: s / norm for c, s in probabilities.items()}
        best = max(probabilities, key=probabilities.get)
        second = max((c for c in scores if c != best), key=scores.get)

        def evidence_weight(w):
            return math.log((1 + self.counts[best][w]) / self.totals[best]) - math.log(
                (1 + self.counts[second][w]) / self.totals[second]
            )

        evidence = sorted(
            (w for w in set(known) if evidence_weight(w) > 0), key=lambda w: (-evidence_weight(w), w)
        )[:6]
        confidence = probabilities[best]
        message = (
            "Категория предложена моделью. Проверьте перед сохранением."
            if confidence >= 0.6
            else "Модель сомневается. Выберите категорию вручную."
        )
        return {
            "category": best,
            "confidence": confidence,
            "evidence": evidence,
            "message": message,
            "scores": probabilities,
        }
