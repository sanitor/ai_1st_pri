import unittest
from native_menu import Menu, parse
from terminal_lab import Seat

SCREENS = {
    "codex": """Question 1/1 (1 unanswered)
Choose format
› 1. PNG                PNG file
  2. JPG                JPG file
  3. None of the above  Optionally, add details in notes (tab)
tab to add notes | enter to submit answer | esc to interrupt""",
    "claude": """☐ Format
Choose format
❯ 1. PNG
     PNG file
  2. JPG
     JPG file
  3. Type something.
────────────
  4. Chat about this
Enter to select · ↑/↓ to navigate · Esc to cancel""",
    "opencode": """▣  Build · mock
┃
┃  Choose format
┃
┃  1. PNG
┃     PNG file
┃  2. JPG
┃     JPG file
┃  3. Type your own answer
┃
┃  ↑↓ select  enter submit  esc dismiss
┃"""
}


def screen(text):
    return dict(status="running", source="screen", tail=text.splitlines())


class MenuTests(unittest.TestCase):
    def test_layouts(self):
        for name, sample in SCREENS.items():
            with self.subTest(name=name):
                self.assertEqual(parse(name, screen(sample)), Menu("Choose format",
                    (("PNG", "PNG file"), ("JPG", "JPG file")), -1 if name == "opencode" else 0))
                for other in SCREENS.keys() - {name}:
                    self.assertIsNone(parse(other, screen(sample)))

    def test_reject_ambiguous_screens(self):
        for name, sample in SCREENS.items():
            for update in (dict(source="screen-unavailable"), dict(status="exited"), dict(draft="draft")):
                self.assertIsNone(parse(name, {**screen(sample), **update}))
            for altered in (sample + "\n$ ", sample + "\nAllow always", sample.replace("2.", "1."),
                            sample.replace("1. PNG", "1. [ ] PNG"), sample.replace("JPG", "PNG"),
                            sample.replace("PNG file", "PNG\nfile"), sample.replace("2. JPG", "2. JPG ✓")):
                self.assertIsNone(parse(name, screen(altered)), name)
            lines = sample.splitlines()
            for i in range(len(lines)):
                self.assertIsNone(parse(name, screen("\n".join(lines[:i]))))

    def test_no_send_on_identity_change(self):
        seat = object.__new__(Seat)
        seat.term = dict(handle="test", incarnationId="old", worktreeId="same")
        seat.used = set()
        def call(*args):
            self.assertEqual(args, ("terminal", "list"))
            return dict(terminals=[dict(seat.term, incarnationId="new", connected=True, orphaned=False)])
        seat.call = call
        with self.assertRaisesRegex(RuntimeError, "gone or replaced"):
            seat.key(screen(SCREENS["codex"]), "enter")


if __name__ == "__main__":
    unittest.main()
