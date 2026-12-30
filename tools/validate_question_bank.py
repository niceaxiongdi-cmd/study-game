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
            assert data["schema_version"] == 1 and len(data["questions"]) == 23 and len(rows) == 7
            sizes[(int(grade), code)] = len(data["questions"])
            assert len({q["prompt"] for q in data["questions"]}) == 23
            assert Counter(q["difficulty"] for q in data["questions"]) == {"basic": 20, "intermediate": 2, "challenge": 1}
            for index, q in enumerate(data["questions"], 1):
                assert q["id"] == f"{code}-g{int(grade):02d}-{index:04d}"
                assert q["id"] not in ids
                ids.add(q["id"])
                assert q["grade"] == int(grade) and q["subject"] == code
                assert q["status"] == "draft" and q["type"] in {"single_choice", "image_choice", "word_fill", "number_fill", "text_entry", "number_entry"}
                assert q["knowledge_id"] and q["curriculum"] and q["difficulty"] in {"basic", "intermediate", "challenge"}
                assert q["audio_key"] is None
                option_images = [o.get("image_key") for o in q["options"] if o.get("image_key")]
                if q["type"] == "image_choice":
                    assert (q["image_key"] and not option_images) or (not q["image_key"] and len(set(option_images)) == 3)
                    for key in ([q["image_key"]] if q["image_key"] else option_images):
                        assert key.isidentifier()
                        assert (ROOT / "data" / "study_icons" / (key + ".png")).read_bytes().startswith(b"\x89PNG\r\n\x1a\n")
                else:
                    assert q["image_key"] is None and not option_images
                if q["type"] in {"word_fill", "number_fill"}:
                    assert "___" in q["prompt"]
                assert q["prompt"] and q["explanation"]
                if q["type"] in {"text_entry", "number_entry"}:
                    assert q["options"] == [] and q["correct_option_id"] == ""
                    assert q["accepted_answers"] and all(isinstance(a, str) and a.strip() for a in q["accepted_answers"])
                    assert q["hint_text"].strip()
                else:
                    assert [o["id"] for o in q["options"]] == ["a", "b", "c"]
                    assert q["correct_option_id"] == "a"
                    assert len({o["text"] for o in q["options"]}) == 3
                if index <= 7:
                    assert [q["prompt"], *[o["text"] for o in q["options"]], q["explanation"], q["type_label"]] == rows[index-1]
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
    assert len(ids) == 414
    assert all(size >= 15 for size in sizes.values())
    print(f"PASS migration: {len(ids)} unique IDs, 18 files, 96 historical mixed-room arrangements + 16 single-subject room arrangements per pool; 126 original questions preserved.")

if __name__ == "__main__":
    validate()
