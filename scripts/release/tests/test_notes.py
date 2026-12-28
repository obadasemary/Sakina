#!/usr/bin/env python3
from __future__ import annotations

import subprocess
import sys
import tempfile
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[3]
SCRIPT = ROOT / "scripts/release/notes.py"

ENGLISH = "The notch can be wide.\n\n- Wide size: a new size.\n- Columns: a new order.\n"
ARABIC = "يمكن أن يكون النوتش عريضًا.\n\n- الحجم العريض: حجم جديد.\n- الأعمدة: ترتيب جديد.\n"
NOTES = f"{ENGLISH}\n## العربية\n\n{ARABIC}"


class NotesTests(unittest.TestCase):
    def run_script(self, command: str, text: str) -> subprocess.CompletedProcess[str]:
        with tempfile.TemporaryDirectory() as folder:
            path = Path(folder) / "notes.md"
            path.write_text(text, encoding="utf-8")
            return subprocess.run(
                [sys.executable, str(SCRIPT), command, str(path)], capture_output=True, text=True, encoding="utf-8"
            )

    def test_accepts_notes_in_both_languages(self) -> None:
        result = self.run_script("check", NOTES)
        self.assertEqual(result.returncode, 0, result.stderr)

    def test_refuses_notes_that_are_not_complete(self) -> None:
        cases = {
            "no Arabic section": ENGLISH,
            "two Arabic sections": f"{NOTES}\n## العربية\n\n{ARABIC}",
            "empty Arabic section": f"{ENGLISH}\n## العربية\n",
            "empty English section": f"## العربية\n\n{ARABIC}",
            "a point left out": NOTES.replace("- الأعمدة: ترتيب جديد.\n", ""),
            "English left in the Arabic section": NOTES.replace("- الأعمدة: ترتيب جديد.", "- Columns: a new order."),
            "Arabic that starts with a Latin word": NOTES.replace("- الأعمدة:", "- macOS الأعمدة:"),
            "HTML": NOTES.replace("حجم جديد", "<b>حجم</b> جديد"),
            "an HTML link": NOTES.replace("حجم جديد", 'حجم <a href="https://example.invalid">جديد</a>'),
            "an HTML comment": NOTES + "\n<!-- مسودة -->\n",
            "a quote that starts with a Latin word": NOTES + "\nعربي\n> macOS عربي\n",
            "a second paragraph in a quote": NOTES + "\n> عربي\n>\n> macOS عربي\n",
        }
        for name, text in cases.items():
            with self.subTest(name):
                result = self.run_script("check", text)
                self.assertEqual(result.returncode, 1)
                self.assertTrue(result.stderr.startswith("error: "), result.stderr)

    def test_a_wrapped_line_may_start_with_a_latin_word(self) -> None:
        result = self.run_script("check", NOTES.replace("حجم جديد", "حجم جديد في\n  macOS"))
        self.assertEqual(result.returncode, 0, result.stderr)

    def test_a_link_in_angle_brackets_is_not_html(self) -> None:
        result = self.run_script("check", NOTES.replace("حجم جديد", "حجم جديد <https://example.invalid/a>"))
        self.assertEqual(result.returncode, 0, result.stderr)

    def test_a_wrapped_line_in_a_quote_may_start_with_a_latin_word(self) -> None:
        for quote in ("> عربي في\n> macOS", "> عربي في\nmacOS"):
            with self.subTest(quote):
                result = self.run_script("check", f"{NOTES}\n{quote}\n")
                self.assertEqual(result.returncode, 0, result.stderr)

    def test_the_release_page_shows_the_arabic_right_to_left(self) -> None:
        result = self.run_script("page", NOTES)
        self.assertEqual(result.returncode, 0, result.stderr)
        self.assertEqual(result.stdout, f'{ENGLISH}\n<div dir="rtl">\n\n## العربية\n\n{ARABIC}\n</div>\n')

    def test_the_page_of_an_older_version_does_not_change(self) -> None:
        for path in sorted((ROOT / "docs/releases").glob("v0.1.[0-5].md")):
            with self.subTest(path.name):
                text = path.read_text(encoding="utf-8")
                self.assertEqual(self.run_script("page", text).stdout, text)


if __name__ == "__main__":
    unittest.main()
