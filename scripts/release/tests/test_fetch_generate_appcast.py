#!/usr/bin/env python3
from __future__ import annotations

import hashlib
import json
import os
import subprocess
import tarfile
import tempfile
import unittest
from pathlib import Path

SCRIPTS = Path(__file__).resolve().parents[1]
REPOSITORY = SCRIPTS.parents[1]
RESOLVED = REPOSITORY / "boringNotch.xcodeproj/project.xcworkspace/xcshareddata/swiftpm/Package.resolved"
CURL = """#!/bin/bash
echo "$@" >> "$DOWNLOADS/requests"
while [[ "$1" != "-o" ]]; do shift; done
cp "$DOWNLOADS/served.tar.xz" "$2"
"""


class FetchGenerateAppcastTests(unittest.TestCase):
    def setUp(self) -> None:
        folder = tempfile.TemporaryDirectory()
        self.addCleanup(folder.cleanup)
        self.folder = Path(folder.name)
        self.output = self.folder / "generate_appcast"
        self.served = self.folder / "served.tar.xz"
        self.archive(self.served, "#!/bin/bash\necho genuine\n")
        self.checksum = self.folder / "sparkle.sha256"
        self.pin(hashlib.sha256(self.served.read_bytes()).hexdigest())
        self.resolved = self.folder / "Package.resolved"
        self.resolved.write_text(
            json.dumps({"pins": [{"identity": "sparkle", "state": {"version": "9.8.7"}}]})
        )
        (self.folder / "curl").write_text(CURL)
        (self.folder / "curl").chmod(0o755)

    def archive(self, path: Path, tool: str) -> None:
        source = self.folder / "tool"
        source.write_text(tool)
        source.chmod(0o755)
        with tarfile.open(path, "w:xz") as archive:
            archive.add(source, "./bin/generate_appcast")

    def pin(self, sha256: str, name: str = "Sparkle-9.8.7.tar.xz") -> None:
        self.checksum.write_text(f"{sha256}  {name}\n")

    def fetch(self) -> subprocess.CompletedProcess:
        return subprocess.run(
            [
                str(SCRIPTS / "fetch_generate_appcast.sh"),
                str(self.output),
                str(self.resolved),
                str(self.checksum),
            ],
            env={
                **os.environ,
                "PATH": f"{self.folder}:{os.environ['PATH']}",
                "DOWNLOADS": str(self.folder),
            },
            capture_output=True,
            text=True,
        )

    def test_installs_the_tool_when_the_bytes_match(self) -> None:
        result = self.fetch()
        self.assertEqual(result.returncode, 0, result.stderr)
        self.assertEqual(subprocess.check_output([str(self.output)], text=True), "genuine\n")
        self.assertIn(
            "https://github.com/sparkle-project/Sparkle/releases/download/9.8.7/Sparkle-9.8.7.tar.xz",
            (self.folder / "requests").read_text(),
        )

    def test_refuses_a_replaced_archive(self) -> None:
        self.archive(self.served, "#!/bin/bash\necho replaced\n")
        result = self.fetch()
        self.assertNotEqual(result.returncode, 0)
        self.assertFalse(self.output.exists())

    def test_refuses_a_version_without_a_checksum(self) -> None:
        self.pin("0" * 64, "Sparkle-9.8.6.tar.xz")
        result = self.fetch()
        self.assertNotEqual(result.returncode, 0)
        self.assertIn("no checksum for Sparkle-9.8.7.tar.xz", result.stderr)
        self.assertFalse((self.folder / "requests").exists())
        self.assertFalse(self.output.exists())

    def test_reads_a_checksum_file_without_a_last_newline(self) -> None:
        self.checksum.write_text(self.checksum.read_text().rstrip("\n"))
        result = self.fetch()
        self.assertEqual(result.returncode, 0, result.stderr)

    def test_refuses_an_empty_checksum(self) -> None:
        for content in ("", "  Sparkle-9.8.7.tar.xz\n"):
            with self.subTest(content=content):
                self.checksum.write_text(content)
                result = self.fetch()
                self.assertNotEqual(result.returncode, 0)
                self.assertIn("no checksum", result.stderr)
                self.assertFalse(self.output.exists())


class SparkleVersionTests(unittest.TestCase):
    def test_the_checksum_is_for_the_version_in_the_app(self) -> None:
        pins = json.loads(RESOLVED.read_text(encoding="utf-8"))["pins"]
        version = next(pin["state"]["version"] for pin in pins if pin["identity"] == "sparkle")
        sha256, name = (SCRIPTS / "sparkle.sha256").read_text(encoding="utf-8").split()
        self.assertEqual(name, f"Sparkle-{version}.tar.xz")
        self.assertRegex(sha256, r"^[0-9a-f]{64}$")


class WorkflowTests(unittest.TestCase):
    def test_the_signing_tool_comes_from_the_checked_script(self) -> None:
        workflow = (REPOSITORY / ".github/workflows/release.yml").read_text(encoding="utf-8")
        fetch = 'scripts/release/fetch_generate_appcast.sh "$RUNNER_TEMP/generate_appcast"'
        use = 'GENERATE_APPCAST="$RUNNER_TEMP/generate_appcast" scripts/release/appcast.sh'
        self.assertLess(workflow.index(fetch), workflow.index(use))


if __name__ == "__main__":
    unittest.main()
