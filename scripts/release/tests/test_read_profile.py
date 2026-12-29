#!/usr/bin/env python3
from __future__ import annotations

import base64
import os
import plistlib
import subprocess
import sys
import tempfile
import unittest
from datetime import datetime
from pathlib import Path

SCRIPTS = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(SCRIPTS))

from provisioning import APP_ID, FOCUS, TEAM  # noqa: E402

ID = "KM569NM77P.io.github.obadasemary.sakina"
PROFILE = {
    "Entitlements": {FOCUS: True, APP_ID: ID, TEAM: "KM569NM77P"},
    "TeamIdentifier": ["KM569NM77P"],
    "ProvisionsAllDevices": True,
    "DeveloperCertificates": [b"certificate"],
    "ExpirationDate": datetime(2044, 12, 20),
}
SECURITY = """#!/bin/bash
cat "${@: -1}"
"""


def secret(**changes) -> str:
    return base64.b64encode(plistlib.dumps({**PROFILE, **changes})).decode()


class ScriptTests(unittest.TestCase):
    def setUp(self) -> None:
        folder = tempfile.TemporaryDirectory()
        self.addCleanup(folder.cleanup)
        self.folder = Path(folder.name)
        self.profile = self.folder / "Sakina.provisionprofile"
        self.certificate = self.folder / "certificate.der"
        self.certificate.write_bytes(b"certificate")
        (self.folder / "security").write_text(SECURITY)
        (self.folder / "security").chmod(0o755)

    def run_script(self, name: str, *arguments: str, **environment: str) -> subprocess.CompletedProcess:
        ours = {"ADHAN_FOCUS", "PROVISIONING_PROFILE", "SIGNING_IDENTITY", "GITHUB_EVENT_NAME"}
        inherited = {key: value for key, value in os.environ.items() if key not in ours}
        return subprocess.run(
            [str(SCRIPTS / name), *arguments],
            env={**inherited, "PATH": f"{self.folder}:{os.environ['PATH']}", **environment},
            capture_output=True,
            text=True,
        )


class ReadProfileTests(ScriptTests):
    def read(self, event: str, value: str = "", trial_with_focus: str = "") -> subprocess.CompletedProcess:
        return self.run_script(
            "read_profile.sh",
            str(self.profile),
            str(self.certificate),
            GITHUB_EVENT_NAME=event,
            PROVISIONING_PROFILE_BASE64=value,
            TRIAL_WITH_FOCUS=trial_with_focus,
        )

    def test_a_tag_includes_the_setting(self) -> None:
        result = self.read("push", secret())
        self.assertEqual(result.returncode, 0, result.stderr)
        self.assertEqual(result.stdout, f"ADHAN_FOCUS=yes\nPROVISIONING_PROFILE={self.profile}\n")
        self.assertEqual(plistlib.loads(self.profile.read_bytes())["TeamIdentifier"], ["KM569NM77P"])

    def test_a_tag_needs_the_profile(self) -> None:
        result = self.read("push")
        self.assertEqual((result.returncode, result.stdout), (1, ""))
        self.assertIn("PROVISIONING_PROFILE_BASE64 is missing", result.stderr)

    def test_a_tag_refuses_a_profile_that_does_not_fit(self) -> None:
        cases = {
            "does not list the certificate": secret(DeveloperCertificates=[b"other"]),
            "expired": secret(ExpirationDate=datetime(2026, 1, 1)),
            "is for": secret(Entitlements={**PROFILE["Entitlements"], APP_ID: "KM569NM77P.io.example"}),
            "is not a provisioning profile": base64.b64encode(b"something else").decode(),
            "not valid base64": "***",
        }
        for message, value in cases.items():
            with self.subTest(message=message):
                result = self.read("push", value)
                self.assertEqual((result.returncode, result.stdout), (1, ""))
                self.assertIn(message, result.stderr)
                self.assertNotIn(value, result.stderr)

    def test_a_trial_chooses(self) -> None:
        self.assertEqual(self.read("workflow_dispatch", secret(), "false").stdout, "ADHAN_FOCUS=no\n")
        self.assertIn("ADHAN_FOCUS=yes", self.read("workflow_dispatch", secret(), "true").stdout)
        self.assertEqual(self.read("workflow_dispatch", "", "true").returncode, 1)


class BuildTests(ScriptTests):
    def test_the_setting_and_the_profile_go_together(self) -> None:
        cases = (
            ({"ADHAN_FOCUS": "yes", "SIGNING_IDENTITY": "x"}, "needs PROVISIONING_PROFILE"),
            ({"ADHAN_FOCUS": "yes", "PROVISIONING_PROFILE": "x"}, "needs SIGNING_IDENTITY"),
            ({"PROVISIONING_PROFILE": "x", "SIGNING_IDENTITY": "x"}, "needs ADHAN_FOCUS=yes"),
            ({"ADHAN_FOCUS": "maybe"}, "expected yes or no"),
        )
        for environment, message in cases:
            with self.subTest(message=message):
                result = self.run_script("build.sh", "0.1.0", "1", str(self.folder / "output"), **environment)
                self.assertEqual(result.returncode, 1)
                self.assertIn(message, result.stderr)


class VerifyTests(ScriptTests):
    def verify(self, **environment: str) -> str:
        app = self.folder / "Sakina.app"
        (app / "Contents").mkdir(parents=True, exist_ok=True)
        (app / "Contents" / "Info.plist").write_bytes(
            plistlib.dumps({"CFBundleIdentifier": "io.github.obadasemary.sakina"})
        )
        result = self.run_script("verify.sh", str(app), "0.1.0", "1", **environment)
        self.assertEqual(result.returncode, 1)
        return result.stderr

    def test_a_release_must_have_the_setting(self) -> None:
        message = "A release must include the Focus setting"
        self.assertIn(message, self.verify(GITHUB_EVENT_NAME="push"))
        self.assertNotIn(message, self.verify(GITHUB_EVENT_NAME="workflow_dispatch"))
        with_focus = self.verify(GITHUB_EVENT_NAME="push", ADHAN_FOCUS="yes")
        self.assertNotIn(message, with_focus)
        self.assertIn("The Focus entitlement is missing", with_focus)
        self.assertIn("The provisioning profile is missing", with_focus)


if __name__ == "__main__":
    unittest.main()
