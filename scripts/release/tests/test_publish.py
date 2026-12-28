#!/usr/bin/env python3
from __future__ import annotations

import os
import subprocess
import tempfile
import unittest
from pathlib import Path

SCRIPT = Path(__file__).resolve().parents[1] / "publish.sh"
OLD_FEED_SCRIPT = SCRIPT.with_name("check_old_feed.sh")

GH = """#!/bin/bash
echo "$*" >> "$STATE/calls"
case "$1 $2" in
  "release view")
    [[ -f "$STATE/release" ]] || exit 1
    if [[ "$*" == *assets* && -f "$STATE/asset" ]]; then echo Sakina.dmg; fi ;;
  "release create") touch "$STATE/release"; cp "$4" "$STATE/asset"; cp "${@: -1}" "$STATE/page.md" ;;
  "release upload") cp "$4" "$STATE/asset" ;;
  "release download") mkdir -p "${@: -1}" && cp "$STATE/asset" "${@: -1}/Sakina.dmg" ;;
  "api --method") if [[ -f "$STATE/pages-down" ]]; then exit 1; fi
    git -C "$STATE/remote.git" show gh-pages:appcast.xml > "$STATE/live.xml" ;;
esac
"""
CURL = """#!/bin/bash
while [[ $# -gt 0 ]]; do [[ "$1" == -o ]] && OUT="$2"; URL="$1"; shift; done
case "$URL" in
  *Sakina.dmg) cp "$STATE/asset" "$OUT" ;;
  https://obadasemary.github.io/Sakina/appcast.xml) cp "$STATE/live.xml" "$OUT" ;;
  https://obadasemary.github.io/sakina/appcast.xml) cp "$STATE/old.xml" "$OUT" ;;
  *) exit 22 ;;
esac
"""


def feed(*versions: tuple[str, int]) -> str:
    entries = "".join(
        f"<item><sparkle:version>{build}</sparkle:version>"
        f"<sparkle:shortVersionString>{version}</sparkle:shortVersionString></item>"
        for version, build in versions
    )
    return (
        '<rss xmlns:sparkle="http://www.andymatuschak.org/xml-namespaces/sparkle">'
        f"<channel>{entries}</channel></rss>"
    )


class PublishTests(unittest.TestCase):
    def setUp(self) -> None:
        folder = tempfile.TemporaryDirectory()
        self.addCleanup(folder.cleanup)
        self.state = Path(folder.name)
        self.output = self.state / "output"
        commands = self.state / "bin"
        for path in (self.output, commands):
            path.mkdir()
        for name, text in (("gh", GH), ("curl", CURL), ("sleep", "#!/bin/bash\n")):
            (commands / name).write_text(text)
            (commands / name).chmod(0o755)
        (self.output / "Sakina.dmg").write_text("dmg")
        (self.state / "notes.md").write_text("notes")
        remote = self.state / "remote.git"
        self.env = {
            **os.environ,
            "STATE": str(self.state),
            "PATH": f"{commands}:{os.environ['PATH']}",
            "GIT_CONFIG_COUNT": "1",
            "GIT_CONFIG_KEY_0": f"url.{remote}.insteadOf",
            "GIT_CONFIG_VALUE_0": "https://github.com/obadasemary/Sakina.git",
        }
        self.git("init", "-q", "--bare", "-b", "gh-pages", str(remote))
        self.set_published_feed(feed())
        (self.state / "live.xml").write_text(feed())

    def git(self, *arguments: str) -> str:
        return subprocess.run(
            ["git", "-c", "user.name=Test", "-c", "user.email=test@example.com", *arguments],
            check=True, capture_output=True, text=True,
        ).stdout

    def set_published_feed(self, text: str) -> None:
        seed = Path(tempfile.mkdtemp(dir=self.state))
        self.git("init", "-q", "-b", "gh-pages", str(seed))
        (seed / "appcast.xml").write_text(text)
        self.git("-C", str(seed), "add", ".")
        self.git("-C", str(seed), "commit", "-qm", "feed")
        self.git("-C", str(seed), "push", "-qf", str(self.state / "remote.git"), "gh-pages")

    def publish(self, version: str, text: str) -> subprocess.CompletedProcess[str]:
        (self.output / "appcast.xml").write_text(text)
        return subprocess.run(
            ["bash", str(SCRIPT), version, str(self.output), str(self.state / "notes.md")],
            env=self.env, capture_output=True, text=True,
        )

    def live(self) -> str:
        return (self.state / "live.xml").read_text()

    def test_publishes_the_release_and_then_the_feed(self) -> None:
        result = self.publish("0.1.0", feed(("0.1.0", 273)))
        self.assertEqual(result.returncode, 0, result.stderr)
        self.assertEqual(self.live(), feed(("0.1.0", 273)))

    def test_the_release_page_shows_the_arabic_right_to_left(self) -> None:
        (self.state / "notes.md").write_text("English\n\n## العربية\n\nعربي\n", encoding="utf-8")
        result = self.publish("0.1.0", feed(("0.1.0", 273)))
        self.assertEqual(result.returncode, 0, result.stderr)
        self.assertEqual(
            (self.state / "page.md").read_text(encoding="utf-8"),
            'English\n\n<div dir="rtl">\n\n## العربية\n\nعربي\n\n</div>\n',
        )

    def test_nothing_is_published_when_the_feed_address_does_not_answer(self) -> None:
        for break_feed in (Path.unlink, lambda path: path.write_text("<html>Not here</html>")):
            with self.subTest():
                break_feed(self.state / "live.xml")
                result = self.publish("0.1.0", feed(("0.1.0", 273)))
                self.assertNotEqual(result.returncode, 0)
                self.assertIn("nothing was published", result.stderr)
                self.assertNotIn("release create", (self.state / "calls").read_text())
                self.assertEqual(self.git("-C", str(self.state / "remote.git"), "show", "gh-pages:appcast.xml"), feed())

    def test_retry_repairs_a_feed_address_that_stopped_answering(self) -> None:
        (self.state / "release").touch()
        (self.state / "asset").write_text("dmg")
        (self.state / "live.xml").unlink()
        result = self.publish("0.1.0", feed(("0.1.0", 273)))
        self.assertEqual(result.returncode, 0, result.stderr)
        self.assertEqual(self.live(), feed(("0.1.0", 273)))

    def test_the_old_address_must_offer_a_version_that_uses_the_new_one(self) -> None:
        def check() -> subprocess.CompletedProcess[str]:
            return subprocess.run(["bash", str(OLD_FEED_SCRIPT)], env=self.env, capture_output=True, text=True)

        for text in (None, "<html>Not here</html>", "not a feed", feed(("0.1.4", 277))):
            with self.subTest(text=text):
                if text:
                    (self.state / "old.xml").write_text(text)
                result = check()
                self.assertNotEqual(result.returncode, 0)
                self.assertIn("docs/release.md", result.stderr)
        (self.state / "old.xml").write_text(feed(("0.1.5", 278), ("0.1.4", 277)))
        result = check()
        self.assertEqual(result.returncode, 0, result.stderr)

    def test_retry_requests_pages_again_when_the_feed_was_already_pushed(self) -> None:
        (self.state / "pages-down").touch()
        self.assertNotEqual(self.publish("0.1.0", feed(("0.1.0", 273))).returncode, 0)
        self.assertEqual(self.live(), feed())
        (self.state / "pages-down").unlink()
        result = self.publish("0.1.0", feed(("0.1.0", 273)))
        self.assertEqual(result.returncode, 0, result.stderr)
        self.assertEqual(self.live(), feed(("0.1.0", 273)))

    def test_retry_attaches_a_missing_download_and_publishes_the_draft(self) -> None:
        (self.state / "release").touch()
        result = self.publish("0.1.0", feed(("0.1.0", 273)))
        self.assertEqual(result.returncode, 0, result.stderr)
        self.assertEqual((self.state / "asset").read_text(), "dmg")
        self.assertIn("--draft=false", (self.state / "calls").read_text())

    def test_a_draft_with_another_download_stays_private(self) -> None:
        (self.state / "release").touch()
        (self.state / "asset").write_text("another dmg")
        self.assertNotEqual(self.publish("0.1.0", feed(("0.1.0", 273))).returncode, 0)
        self.assertNotIn("release edit", (self.state / "calls").read_text())
        self.assertEqual(self.live(), feed())

    def test_retry_of_an_old_release_keeps_the_newer_one(self) -> None:
        both = feed(("0.2.0", 274), ("0.1.0", 273))
        self.set_published_feed(both)
        result = self.publish("0.1.0", feed(("0.1.0", 273)))
        self.assertEqual(result.returncode, 0, result.stderr)
        self.assertEqual(self.live(), both)

    def test_an_old_release_missing_from_the_feed_is_refused(self) -> None:
        for build in (273, 274):
            with self.subTest(build=build):
                self.set_published_feed(feed(("0.2.0", build)))
                result = self.publish("0.1.0", feed(("0.1.0", 273)))
                self.assertNotEqual(result.returncode, 0)
                self.assertIn("as new as version 0.1.0", result.stderr)
                self.assertEqual(self.live(), feed())


if __name__ == "__main__":
    unittest.main()
