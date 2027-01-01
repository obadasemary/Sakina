#!/usr/bin/env python3
from __future__ import annotations

import os
import plistlib
import sys
from pathlib import Path

SANDBOX = "com.apple.security.app-sandbox"
TOOL = "Contents/Helpers/SakinaReopener"


def problems(app: Path, bundle: str, entitlements: dict, identifier: str) -> list[str]:
    label = f"{bundle}.reopener"
    tool = app / TOOL
    agent_file = app / f"Contents/Library/LaunchAgents/{label}.plist"
    if not (tool.is_file() and os.access(tool, os.X_OK)):
        return ["The helper that opens Sakina again is missing"]
    if not agent_file.is_file():
        return [f"{agent_file.name} is missing"]

    agent = plistlib.loads(agent_file.read_bytes())
    expected = {"Label": label, "BundleProgram": TOOL, "AssociatedBundleIdentifiers": bundle, "KeepAlive": True}
    found = [
        f"{key} in {agent_file.name} is '{agent.get(key)}', expected '{value}'"
        for key, value in expected.items()
        if agent.get(key) != value
    ]
    if entitlements != {SANDBOX: True}:
        found.append(f"The helper has the entitlements {entitlements}, expected only the sandbox")
    if identifier != label:
        found.append(f"The helper is signed as '{identifier}', expected '{label}'")
    return found


def main(arguments: list[str]) -> int:
    app, bundle, entitlements, identifier = arguments
    content = Path(entitlements).read_bytes()
    found = problems(Path(app), bundle, plistlib.loads(content) if content else {}, identifier)
    for problem in found:
        print(f"error: {problem}", file=sys.stderr)
    return 1 if found else 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
