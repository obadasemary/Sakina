import contextlib
import io
import unittest

import check_sizes as cs

SURAHS = range(1, 115)


def reciter(code="a/r1", without=()):
    return {
        "id": code,
        "audio": f"https://example.org/{code}/",
        "sizes": [1000 + surah for surah in SURAHS],
        "withoutVerses": list(without),
    }


class Server:
    def __init__(self, changed=None, failing=()):
        self.changed = changed or {}
        self.failing = failing
        self.asked = []

    def __call__(self, address):
        self.asked.append(address)
        surah = int(address[-7:-4])
        if surah in self.failing:
            raise OSError("no answer")
        return self.changed.get(surah, 1000 + surah), address


class CheckTests(unittest.TestCase):
    def check(self, server, *reciters):
        printed = io.StringIO()
        with contextlib.redirect_stdout(printed):
            passed = cs.check(list(reciters), server)
        return passed, printed.getvalue()

    def test_equal_sizes_pass_and_every_file_is_asked(self):
        server = Server()
        passed, printed = self.check(server, reciter(), reciter("b/r1"))
        self.assertTrue(passed)
        self.assertIn("228 of 228", printed)
        self.assertEqual(len(set(server.asked)), 228)

    def test_another_size_fails_when_the_surah_shows_verses(self):
        passed, printed = self.check(Server({27: 5}), reciter())
        self.assertFalse(passed)
        self.assertIn("a/r1 27: 5 bytes, bundled 1027", printed)

    def test_another_size_is_only_mentioned_when_the_surah_has_no_verses(self):
        passed, printed = self.check(Server({27: 5}), reciter(without=[27]))
        self.assertTrue(passed)
        self.assertIn("a/r1 27: 5 bytes, bundled 1027, already without verses", printed)

    def test_a_file_that_does_not_answer_fails_even_without_verses(self):
        passed, printed = self.check(Server(failing=[1, 27]), reciter(without=[27]))
        self.assertFalse(passed)
        self.assertIn("a/r1 1: no answer", printed)
        self.assertIn("a/r1 27: no answer", printed)

    def test_the_other_files_are_asked_where_the_first_one_leads(self):
        asked = []

        def server(address):
            asked.append(address)
            return 1000 + int(address[-7:-4]), address.replace("example.org", "cdn.example.org")

        self.assertTrue(self.check(server, reciter())[0])
        first = "https://example.org/a/r1/001.mp3"
        others = [f"https://cdn.example.org/a/r1/{surah:03d}.mp3" for surah in range(2, 115)]
        self.assertEqual(sorted(asked), sorted([first, *others]))


if __name__ == "__main__":
    unittest.main()
