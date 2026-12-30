"""M0 static baseline. Does not parse or execute GDScript."""
from collections import Counter
from itertools import permutations, product
from pathlib import Path
import json
import re


ROOT = Path(__file__).resolve().parents[1]
SUBJECTS = {"语文", "数学", "英语"}
VOCAB_TYPES = {"单词认读", "单词匹配", "颜色单词", "数字单词"}


def main():
    project = (ROOT / "project.godot").read_text(encoding="utf-8")
    main_scene = re.search(r'run/main_scene="res://([^"]+)"', project)
    assert main_scene, "Missing main scene"
    scene = ROOT / main_scene.group(1)
    assert scene.is_file(), scene
    for ref in re.findall(r'path="res://([^"]+)"', scene.read_text(encoding="utf-8")):
        assert (ROOT / ref).is_file(), ref

    source = (ROOT / "scripts/question_bank.gd").read_text(encoding="utf-8")
    bank = json.loads(
        source.split("const GRADE_BANK = ", 1)[1].split("\n\nstatic func", 1)[0]
    )
    assert set(bank) == set(map(str, range(1, 7)))
    total = 0
    for grade, subjects in bank.items():
        assert set(subjects) == SUBJECTS
        for subject, rows in subjects.items():
            assert len(rows) == 7, (grade, subject)
            assert len({row[0] for row in rows}) == len(rows), (grade, subject)
            for row in rows:
                assert len(row) == 6
                assert all(isinstance(value, str) and value.strip() for value in row)
                assert len(set(row[1:4])) == 3, row
                if int(grade) <= 2 and subject == "英语":
                    assert row[5] in VOCAB_TYPES, row
                total += 1

    combinations = 0
    for order in permutations(sorted(SUBJECTS)):
        for sizes in product((2, 3), repeat=4):
            counts = Counter(order)  # Boss: one question per subject.
            for index, count in enumerate(sizes):
                counts[order[index % 3]] += count
            assert 11 <= sum(counts.values()) <= 15
            for subjects in bank.values():
                assert all(count <= len(subjects[subject]) for subject, count in counts.items())
            combinations += 1

    script = (ROOT / "scripts/main.gd").read_text(encoding="utf-8")
    assert 'Bank.for_subject(subject, selected_grade)' in script
    assert not re.search(r"Bank\.for_subject\(subject\)", script)
    assert total == 126
    print(f"PASS static: {total} questions, 6 grades, 3 subjects, {combinations} room arrangements")
    print("Godot parser, UI, combat execution and timing are NOT tested by this script.")


if __name__ == "__main__":
    main()
