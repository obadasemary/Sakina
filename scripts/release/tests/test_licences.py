#!/usr/bin/env python3
from __future__ import annotations

import json
import re
import unittest
from pathlib import Path

REPOSITORY = Path(__file__).resolve().parents[3]
PROJECT = REPOSITORY / "boringNotch.xcodeproj"
RESOLVED = PROJECT / "project.xcworkspace/xcshareddata/swiftpm/Package.resolved"
NOT_IN_THE_APP = {"swift-syntax": "Only the macros of Defaults use it, and they are not part of the app"}


class LicenceTests(unittest.TestCase):
    def setUp(self) -> None:
        self.notices = (REPOSITORY / "THIRD_PARTY_LICENSES").read_text(encoding="utf-8")
        self.pins = json.loads(RESOLVED.read_text(encoding="utf-8"))["pins"]

    def test_every_package_in_the_app_is_named(self) -> None:
        named = "\n".join(re.findall(r"applies to:\n(.*?)\n-{77}\n", self.notices, re.S))
        for pin in self.pins:
            if pin["identity"] in NOT_IN_THE_APP:
                continue
            address = pin["location"].removesuffix(".git")
            with self.subTest(package=pin["identity"]):
                self.assertRegex(named, re.escape(address) + r"(?![\w.-])")

    def test_every_exception_is_still_a_package(self) -> None:
        self.assertLessEqual(NOT_IN_THE_APP.keys(), {pin["identity"] for pin in self.pins})

    def test_the_app_carries_both_licence_files(self) -> None:
        project = (PROJECT / "project.pbxproj").read_text(encoding="utf-8")
        resources = project.split("/* Begin PBXResourcesBuildPhase section */")[1]
        resources = resources.split("/* End PBXResourcesBuildPhase section */")[0]
        self.assertIn("/* LICENSE in Resources */", resources)
        self.assertIn("/* THIRD_PARTY_LICENSES in Resources */", resources)


if __name__ == "__main__":
    unittest.main()
