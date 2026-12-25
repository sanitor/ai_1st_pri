"""Test user-directed terminal controls only on two disposable local menu fixtures."""
import os
from pathlib import Path
import shlex
import sys
import tempfile
import time
import tty

from sandbox_orca import check, isolated_orca


def menu(name):
    tty.setraw(0)
    selected = 0
    options = ["PNG", "JPG"]
    while True:
        print("\033[2J\033[H" + name + " format", end="\r\n")
        for i, option in enumerate(options):
            print(("> " if i == selected else "  ") + option, end="\r\n", flush=True)
        key = os.read(0, 1)
        if key == b"\x1b":
            code = os.read(0, 1) + os.read(0, 1)
            if code in (b"[A", b"[B"):
                selected = 0 if code == b"[A" else 1
        elif key in (b"\r", b"\n"):
            print("confirmed " + options[selected], end="\r\n", flush=True)
            time.sleep(90)
            return


def run(root):
    with isolated_orca(root) as (call, create):
        seats = []
        for name in ("first", "second"):
            # Replace the shell so this test never falls back to a command prompt.
            cmd = shlex.join([sys.executable, str(Path(__file__).resolve()), "--menu", name])
            seats.append(create(name, "exec " + cmd))

        def snapshot(seat):
            live = [t for t in call("terminal", "list")["terminals"]
                    if t["handle"] == seat["handle"] and t["incarnationId"] == seat["incarnationId"]
                    and t["worktreeId"] == seat["worktreeId"] and t["connected"] and not t["orphaned"]]
            check(len(live) == 1, "Fixture terminal replaced")
            return call("terminal", "read", "--terminal", seat["handle"], "--screen")["terminal"]["tail"]

        def expect(seat, name, marker):
            for _ in range(8):
                content = snapshot(seat)
                if name + " format" in content and marker in content:
                    return
                time.sleep(.2)
            raise RuntimeError("Unexpected fixture screen")

        first, second = seats
        expect(first, "first", "> PNG")
        expect(second, "second", "> PNG")
        print("PASS two independent live menu screens in one worktree")
        # Two separate user gestures. Never infer Enter from a model response.
        call("terminal", "send", "--terminal", first["handle"], "--text", "\x1b[B")
        expect(first, "first", "> JPG")
        expect(second, "second", "> PNG")
        print("PASS cursor moved on the intended menu, no submission")
        call("terminal", "send", "--terminal", first["handle"], "--enter")
        expect(first, "first", "confirmed JPG")
        expect(second, "second", "> PNG")
        print("PASS separate confirmation, second menu untouched")


if __name__ == "__main__":
    if len(sys.argv) == 3 and sys.argv[1] == "--menu":
        menu(sys.argv[2])
    else:
        with tempfile.TemporaryDirectory(dir="/tmp", prefix="pri-menu.") as folder:
            run(Path(folder).resolve())
