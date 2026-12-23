import math
import re
from collections import Counter, defaultdict

STOP = set(
    "не на по за от из во со при под как для это тот все или уже там над нам очень нужно после его меня что нет если наш раз без работает могу мой".split()
)


def tokens(s):
    return [
        t
        for t in re.findall(r"[a-zа-я0-9]+", s.casefold().replace("ё", "е"))
        if len(t) >= 2 and t not in STOP
    ]


def features(word):
    return {word} | {word[i : i + 3] for i in range(len(word) - 2)}


def vector(s):
    return Counter(f for token in tokens(s) for f in features(token))


class Similarity:
    def __init__(self, items):
        self.items = {r["id"]: dict(r) for r in items}
        counts = {i: vector(t["title"] + " " + t["description"]) for i, t in self.items.items()}
        df = Counter(f for v in counts.values() for f in v)
        self.idf = {f: 1 + math.log((1 + len(counts)) / (1 + n)) for f, n in df.items()}
        self.index = defaultdict(list)
        for i, v in counts.items():
            for f, x in self.normalize(v).items():
                self.index[f].append((i, x))

    def normalize(self, counts):
        v = {f: (1 + math.log(n)) * self.idf[f] for f, n in counts.items() if f in self.idf}
        length = math.sqrt(sum(x * x for x in v.values())) or 1
        return {f: x / length for f, x in v.items()}

    def search(self, query, exclude=None, limit=5):
        scores = Counter()
        q = self.normalize(vector(query))
        for f, x in q.items():
            for i, y in self.index[f]:
                if i != exclude:
                    scores[i] += x * y
        out = []
        for i, score in scores.most_common(limit):
            if score < 0.09:
                continue
            t = self.items[i]
            common = set(tokens(query)) & set(tokens(t["title"] + " " + t["description"]))
            why = ", ".join(sorted(common, key=lambda w: (-len(w), w))[:4])
            out.append(
                {
                    **t,
                    "similarity": round(100 * score),
                    "match": ("Общие слова: " + why) if why else "Есть похожие части слов",
                }
            )
        return out
