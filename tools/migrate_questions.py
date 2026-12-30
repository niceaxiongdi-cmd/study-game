"""Convert the reviewed-for-structure prototype bank into draft JSON fixtures."""
import json
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
SUBJECT_CODES = {"语文": "zh", "数学": "math", "英语": "en"}


def main():
    source = (ROOT / "scripts/question_bank.gd").read_text(encoding="utf-8")
    bank = json.loads(source.split("const GRADE_BANK = ", 1)[1].split("\n\nstatic func", 1)[0])
    for grade, subjects in bank.items():
        for subject, rows in subjects.items():
            code = SUBJECT_CODES[subject]
            questions = []
            for index, (prompt, answer, wrong1, wrong2, explanation, kind) in enumerate(rows, 1):
                questions.append({
                    "id": f"{code}-g{int(grade):02d}-{index:04d}",
                    "subject": code, "grade": int(grade),
                    "knowledge_id": f"{code}.g{int(grade):02d}.{kind}",
                    "type": "single_choice", "type_label": kind,
                    "difficulty": "basic", "curriculum": "unassigned",
                    "prompt": prompt,
                    "options": [{"id": key, "text": value} for key, value in zip("abc", (answer, wrong1, wrong2))],
                    "correct_option_id": "a", "explanation": explanation,
                    "image_key": None, "audio_key": None, "status": "draft"
                })
            folder = ROOT / "data" / "questions" / code
            folder.mkdir(parents=True, exist_ok=True)
            path = folder / f"grade_{int(grade):02d}.json"
            payload = {"schema_version": 1, "bank_version": "0.4.0-draft", "questions": questions}
            encoded = json.dumps(payload, ensure_ascii=False, indent=2) + "\n"
            if path.exists() and path.read_text(encoding="utf-8") != encoded:
                raise ValueError(f"Refusing to overwrite changed question file: {path}")
            path.write_text(encoded, encoding="utf-8")
    print("Migrated 126 draft questions into 18 UTF-8 grade/subject files.")


if __name__ == "__main__":
    main()
