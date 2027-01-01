#!/usr/bin/env python3
from __future__ import annotations

import plistlib
import sys
import tempfile
import unittest
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))

from reopener import SANDBOX, problems  # noqa: E402

APP_ID = "io.example.app"
REPOSITORY = Path(__file__).resolve().parents[3]
AGENT = {
    "Label": "io.example.app.reopener",
    "BundleProgram": "Contents/Helpers/SakinaReopener",
    "AssociatedBundleIdentifiers": "io.example.app",
    "KeepAlive": True,
}


class ReopenerTests(unittest.TestCase):
    def setUp(self) -> None:
        folder = tempfile.TemporaryDirectory()
        self.addCleanup(folder.cleanup)
        self.app = Path(folder.name) / "Sakina.app"
        self.tool = self.app / "Contents/Helpers/SakinaReopener"
        self.tool.parent.mkdir(parents=True)
        self.tool.write_bytes(b"tool")
        self.tool.chmod(0o755)
        self.agent = self.app / f"Contents/Library/LaunchAgents/{APP_ID}.reopener.plist"
        self.agent.parent.mkdir(parents=True)
        self.write(AGENT)

    def write(self, agent: dict) -> None:
        self.agent.write_bytes(plistlib.dumps(agent))

    def check(self, entitlements: dict | None = None, identifier: str = f"{APP_ID}.reopener") -> list[str]:
        return problems(self.app, APP_ID, {SANDBOX: True} if entitlements is None else entitlements, identifier)

    def test_accepts_the_helper(self) -> None:
        self.assertEqual(self.check(), [])

    def test_needs_the_tool(self) -> None:
        self.tool.unlink()
        self.assertEqual(self.check(), ["The helper that opens Sakina again is missing"])

    def test_needs_the_agent_file(self) -> None:
        self.agent.unlink()
        self.assertEqual(self.check(), [f"{self.agent.name} is missing"])

    def test_rejects_an_agent_file_for_something_else(self) -> None:
        for key in AGENT:
            with self.subTest(key=key):
                self.write({**AGENT, key: "other"})
                self.assertEqual(len(self.check()), 1)
                self.assertIn(key, self.check()[0])

    def test_the_tool_has_only_the_sandbox(self) -> None:
        for entitlements in ({}, {SANDBOX: False}, {SANDBOX: True, "com.apple.security.network.client": True}):
            with self.subTest(entitlements=entitlements):
                self.assertEqual(len(self.check(entitlements)), 1)

    def test_the_tool_is_signed_with_its_own_identifier(self) -> None:
        self.assertEqual(len(self.check(identifier="SakinaReopener")), 1)

    def test_the_agent_file_in_the_repository_is_right(self) -> None:
        source = REPOSITORY / "SakinaReopener/io.github.obadasemary.sakina.reopener.plist"
        agent = plistlib.loads(source.read_bytes())
        expected = {key: str(value).replace(APP_ID, "io.github.obadasemary.sakina") for key, value in AGENT.items()}
        self.assertEqual({key: str(value) for key, value in agent.items()}, expected)


if __name__ == "__main__":
    unittest.main()
