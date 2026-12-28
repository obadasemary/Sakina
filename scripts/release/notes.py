#!/usr/bin/env python3
from __future__ import annotations

import argparse
import re
import sys
from pathlib import Path

HEADING = "## العربية"
HEADING_LINE = re.compile(rf"^{HEADING}[ \t]*$\n?", re.MULTILINE)
POINT = re.compile(r"^\s*(?:[-*+]|\d+[.)])\s+")
MARKUP = re.compile(r"^\s*#+\s+")
QUOTE = re.compile(r"^[ \t]*(?:>[ \t]*)+")
HTML = re.compile(r"</?[a-zA-Z][a-zA-Z0-9-]*(?:[\s/][^>]*)?>|<![^>]*>")


def split(text: str) -> tuple[str, str]:
    parts = HEADING_LINE.split(text)
    if len(parts) != 2:
        raise ValueError(f'The notes need one "{HEADING}" heading, with the Arabic under it')
    return parts[0], parts[1]


def paragraphs(text: str) -> list[str]:
    found: list[str] = []
    after_gap = True
    depth = 0
    for line in text.splitlines():
        quote = QUOTE.match(line)
        marks = quote.group().count(">") if quote else 0
        body = line[quote.end():] if quote else line
        if not body.strip():
            after_gap = True
            depth = marks
            continue
        if after_gap or marks > depth or POINT.match(body) or MARKUP.match(body):
            found.append(body)
            depth = marks
        after_gap = False
    return found


def starts_in_arabic(line: str) -> bool:
    text = MARKUP.sub("", POINT.sub("", line))
    letter = next((character for character in text if character.isalpha()), "")
    return "\u0600" <= letter <= "\u06ff"


def check(text: str) -> None:
    english, arabic = split(text)
    if not english.strip() or not arabic.strip():
        raise ValueError("The notes need both English and Arabic")
    if HTML.search(text):
        raise ValueError("The update window does not show HTML, so use Markdown only")
    for line in paragraphs(arabic):
        if not starts_in_arabic(line):
            raise ValueError(f"Start this with an Arabic word, or it is shown left to right: {line.strip()}")
    points = [sum(bool(POINT.match(line)) for line in part.splitlines()) for part in (english, arabic)]
    if points[0] != points[1]:
        raise ValueError(f"The English has {points[0]} points and the Arabic has {points[1]}")


def page(text: str) -> str:
    if not HEADING_LINE.search(text):
        return text
    english, arabic = split(text)
    return f'{english}<div dir="rtl">\n\n{HEADING}\n\n{arabic.strip()}\n\n</div>\n'


def main() -> int:
    parser = argparse.ArgumentParser(description="Check release notes in English and Arabic.")
    parser.add_argument("command", choices=("check", "page"))
    parser.add_argument("notes", type=Path)
    args = parser.parse_args()
    try:
        text = args.notes.read_text(encoding="utf-8")
        if args.command == "check":
            check(text)
        else:
            sys.stdout.reconfigure(encoding="utf-8")
            sys.stdout.write(page(text))
    except (ValueError, OSError) as error:
        print(f"error: {error}", file=sys.stderr)
        return 1
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
