import re
import unittest
from pathlib import Path

WORKFLOW = Path(__file__).resolve().parents[3] / ".github/workflows/release.yml"


class ReleaseWorkflowTests(unittest.TestCase):
    def test_publishing_waits_for_the_release_environment(self) -> None:
        text = WORKFLOW.read_text(encoding="utf-8")
        publish = re.search(r"^  publish:\n(?:    .*\n|\n)+", text, re.MULTILINE)
        self.assertIsNotNone(publish)
        self.assertIn("\n    environment: release\n", publish.group())


if __name__ == "__main__":
    unittest.main()
