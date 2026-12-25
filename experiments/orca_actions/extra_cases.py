"""Additional fixed gestures exercised only in disposable terminals, without UI."""
from contextlib import ExitStack
from pathlib import Path
import tempfile

from terminal_lab import CLIENTS, Seat, bubble, check, isolated_orca, parse


def showing(seat, *markers):
    def matches(frame):
        text = "\n".join(frame["tail"])
        return all(x in text for x in markers)
    return seat.wait(matches, "expected fixture state unavailable")


def multi(seat):
    claude = seat.name == "claude"
    tick = "[✔]" if claude else "[✓]"
    frame = showing(seat, "Choose format", "[ ] PNG", "[ ] JPG")
    check(parse(seat.name, frame) is None, "Multi-select mistaken for single choice")
    labels = [o["label"] for o in seat.question["options"]]
    selected = bubble(seat.name, seat.question["question"], labels, [0, 1], False)
    # This replay only knows the fixed two-toggle sequence below.
    check(selected == [0, 1], "Unexpected multi-select result")
    seat.key(frame, "enter" if claude else "1")
    frame = showing(seat, tick + " PNG", "[ ] JPG")
    if claude:
        seat.key(frame, "\x1b[B")
        frame = showing(seat, "❯ 2. [ ] JPG")
    seat.key(frame, "enter" if claude else "2")
    frame = showing(seat, tick + " PNG", tick + " JPG")
    seat.key(frame, "\t")
    frame = showing(seat, "Review", "PNG, JPG", "Submit answers" if claude else "enter submit")
    check(not seat.answers, "Premature submission")
    seat.key(frame, "enter")
    seat.received("PNG+JPG")
    print("PASS", seat.name, "multi-select and review")


def text(seat):
    opencode = seat.name == "opencode"
    frame = seat.menu(-1 if opencode else 0)
    if opencode:
        seat.key(frame, "3")
        frame = seat.wait(lambda f: sum("Type your own answer" in x for x in f["tail"]) == 2, "no text input")
    else:
        seat.key(frame, "\x1b[B")
        seat.key(seat.menu(1), "\x1b[B")
        frame = showing(seat, "› 3. None" if seat.name == "codex" else "❯ 3. Type")
        if seat.name == "codex":
            seat.key(frame, "\t")
            frame = seat.wait(lambda f: f.get("draft") == "Add notes", "no note editor")
    seat.key(frame, "WEBP")
    if seat.name == "codex":
        frame = seat.wait(lambda f: f.get("draft") == "WEBP", "no note")
    else:
        frame = showing(seat, "WEBP")
    seat.key(frame, "enter")
    if seat.name == "codex":
        showing(seat, "received None of the above")
        check(seat.answers == [["None of the above", "user_note: WEBP"]], "missing note")
    else:
        seat.received("WEBP")
    print("PASS", seat.name, "custom answer / note")


def race(seat, other):
    first = seat.menu(0)
    untouched = other.menu(0)
    # Emulate a competing response outside the bubble, in our own private fixture.
    seat.call("terminal", "send", "--terminal", seat.term["handle"], "--enter")
    seat.received("PNG")
    for reason in ["Stale screen", "Duplicate action"]:
        try:
            seat.key(first, "enter")
        except RuntimeError as err:
            check(str(err) == reason, "Unexpected failure")
        else:
            raise RuntimeError("Old answer accepted")
    check(other.menu(0)["tail"] == untouched["tail"] and not other.answers, "Other terminal changed")
    print("PASS original terminal answered first, stale click and duplicate rejected, sibling unchanged")


def run(root):
    with ExitStack() as stack:
        call, create = stack.enter_context(isolated_orca(root))

        def new(name, mode):
            return Seat(stack, root, call, create, name, mode)

        texts = [new(name, "text") for name in CLIENTS]
        for name in ("claude", "opencode"):
            seat = new(name, "permission")
            marker = "Do you want to create" if name == "claude" else "Permission required"
            frame = showing(seat, marker, name + "-fixture.txt")
            check(parse(name, frame) is None and not seat.answers, "Unexpected approval")
            check(not (root / "sample" / (name + "-fixture.txt")).exists(), "Unexpected file")
            print("PASS", name, "write permission excluded")
        race(new("codex", "race"), texts[0])
        for seat in texts:
            text(seat)
        for name in ("claude", "opencode"):
            multi(new(name, "multi"))


if __name__ == "__main__":
    with tempfile.TemporaryDirectory(dir="/tmp", prefix="pri8-") as tmp:
        run(Path(tmp).resolve())
