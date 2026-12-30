"""Validate the grade/subject JSON draft bank and prove lossless migration."""
from collections import Counter
from itertools import permutations, product
from pathlib import Path
import json

ROOT = Path(__file__).resolve().parents[1]
CODES = {"语文": "zh", "数学": "math", "英语": "en"}
VOCAB = {"单词认读", "单词匹配", "颜色单词", "数字单词"}

def validate():
    source = (ROOT / "scripts/question_bank.gd").read_text(encoding="utf8")
    original = json.loads(source.split("const GRADE_BANK = ", 1)[1].split("\n\nstatic func", 1)[0])
    ids = set()
    sizes = {}
    for grade, subjects in original.items():
        for subject, rows in subjects.items():
            code = CODES[subject]
            path = ROOT / "data" / "questions" / code / f"grade_{int(grade):02d}.json"
            data = json.loads(path.read_text(encoding="utf8"))
            assert data["schema_version"] == 1 and len(data["questions"]) == len(rows) == 7
            sizes[(int(grade), code)] = len(rows)
            for index, (q, row) in enumerate(zip(data["questions"], rows), 1):
                assert q["id"] == f"{code}-g{int(grade):02d}-{index:04d}"
                assert q["id"] not in ids
                ids.add(q["id"])
                assert q["grade"] == int(grade) and q["subject"] == code
                assert q["status"] == "draft" and q["type"] == "single_choice"
                assert q["knowledge_id"] and q["curriculum"] and q["difficulty"] in {"basic", "intermediate", "challenge"}
                assert q["image_key"] is None and q["audio_key"] is None
                assert q["prompt"] and q["explanation"]
                assert [o["id"] for o in q["options"]] == ["a", "b", "c"]
                assert q["correct_option_id"] == "a"
                assert len({o["text"] for o in q["options"]}) == 3
                assert [q["prompt"], *[o["text"] for o in q["options"]], q["explanation"], q["type_label"]] == row
                if int(grade) <= 2 and code == "en":
                    assert q["type_label"] in VOCAB
    arrangements = 0
    for order in permutations(CODES.values()):
        for counts in product((2, 3), repeat=4):
            needed = Counter(order)
            for i, count in enumerate(counts):
                needed[order[i % 3]] += count
            assert all(sizes[(grade, code)] >= n for code, n in needed.items() for grade in range(1, 7))
            arrangements += 1
    assert len(ids) == 126
    print(f"PASS migration: {len(ids)} unique IDs, 18 files, 96 room arrangements; all original text/answers preserved.")

if __name__ == "__main__":
    validate()
