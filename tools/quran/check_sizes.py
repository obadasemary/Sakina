#!/usr/bin/env python3
"""Compare the size of every recitation on the server with the size its bundled verse times belong to."""

from __future__ import annotations

import json
import sys
import urllib.request
from collections.abc import Callable
from concurrent.futures import ThreadPoolExecutor
from pathlib import Path

RECITATIONS = Path(__file__).resolve().parents[2] / "Packages/SakinaKit/Sources/SakinaKit/Resources/recitations.json"
USER_AGENT = "content-builder/1.0"
REQUESTS_AT_ONCE = 16
TRIES = 3

Answer = tuple[int, str]


def ask(address: str) -> Answer:
    request = urllib.request.Request(address, headers={"User-Agent": USER_AGENT}, method="HEAD")
    for attempt in range(1, TRIES + 1):
        try:
            with urllib.request.urlopen(request, timeout=30) as response:
                return int(response.headers["Content-Length"]), response.url
        except (OSError, TypeError):
            if attempt == TRIES:
                raise
    raise AssertionError


def sizes_on_server(reciter: dict, ask: Callable[[str], Answer]) -> list[int | None]:
    def size(address: str) -> Answer | None:
        try:
            return ask(address)
        except (OSError, TypeError):
            return None

    first = size(f"{reciter['audio']}001.mp3")
    base = first[1].removesuffix("001.mp3") if first else reciter["audio"]
    with ThreadPoolExecutor(REQUESTS_AT_ONCE) as pool:
        others = pool.map(lambda surah: size(f"{base}{surah:03d}.mp3"), range(2, len(reciter["sizes"]) + 1))
        return [answer and answer[0] for answer in (first, *others)]


def check(reciters: list[dict], ask: Callable[[str], Answer] = ask) -> bool:
    equal = total = 0
    passed = True
    for reciter in reciters:
        for surah, (actual, bundled) in enumerate(zip(sizes_on_server(reciter, ask), reciter["sizes"], strict=True), 1):
            total += 1
            if actual == bundled:
                equal += 1
            elif actual is None:
                passed = False
                print(f"{reciter['id']} {surah}: no answer", flush=True)
            else:
                hides_verses = surah in reciter["withoutVerses"]
                passed = passed and hides_verses
                note = ", already without verses" if hides_verses else ""
                print(f"{reciter['id']} {surah}: {actual} bytes, bundled {bundled}{note}", flush=True)
    print(f"{equal} of {total} files have the bundled size")
    return passed


if __name__ == "__main__":
    sys.exit(0 if check(json.loads(RECITATIONS.read_text(encoding="utf-8"))) else 1)
