"""End-to-end experiment. Only private fixtures created here can receive input."""
import argparse
from contextlib import ExitStack
import json
from pathlib import Path
import re
import shlex
import subprocess
import tempfile
import time

from codex_peer import backend
from format_question import format_question
from native_fixture import provider
from native_menu import parse
from sandbox_orca import check, isolated_orca

REPO = Path(__file__).resolve().parents[2]
CLIENTS = {"codex": "Codex CLI", "claude": "Claude Code", "opencode": "OpenCode"}


def bubble(name, question, options, click, interactive, single=False):
    data = dict(client=CLIENTS[name], question=question, options=options, single=single)
    data["multiple"] = isinstance(click, list)
    if not interactive:
        data["click"] = click
    cmd = [str(REPO / ".tools/Godot.app/Contents/MacOS/Godot"), "--path", str(REPO / "apps/desktop"),
           "--audio-driver", "Dummy", "--rendering-method", "mobile", "--rendering-driver", "metal",
           "--script", "res://tests/terminal_replay.gd", "--", json.dumps(data)]
    result = subprocess.run(cmd, timeout=45, text=True, stdout=subprocess.PIPE)
    if interactive and result.returncode == 1:
        return None
    result.check_returncode()
    output = result.stdout
    if data["multiple"]:
        results = re.findall(r"^FIXTURE_MULTI=(.+)$", output, re.M)
        check(len(results) == 1, "Missing selection")
        selected = json.loads(results[0])
        check(selected and selected == sorted(set(selected))
              and all(type(i) is int and 0 <= i < len(options) for i in selected), "Invalid selection")
        return selected
    matches = re.findall(r"^FIXTURE_CHOICE=(\d+)$", output, re.M)
    check(len(matches) == 1 and int(matches[0]) < len(options), "Invalid bubble result")
    return int(matches[0])


class Seat:
    def __init__(self, stack, root, call, create, name, mode="single", prepared=None):
        folder = root / (name + mode)
        localized = "wrapped" if mode == "wrapped" else mode == "single"
        self.question = format_question(localized)
        if prepared:
            command, self.answers = prepared
        elif name == "codex":
            _, command, self.answers = stack.enter_context(backend(folder, localized, direct=True))
        else:
            command, self.answers = stack.enter_context(provider(
                folder, name, multi=mode == "multi", permission=mode == "permission", localized=localized))
        self.term = create(name + mode, command if prepared else "exec " + command)
        self.call = call
        self.name = name
        self.notes = name == "codex" and mode == "text"
        self.used = set()

    def screen(self, polling=False):
        t = self.term
        live = [item for item in self.call("terminal", "list")["terminals"]
                if all(t.get(k) and item.get(k) == t[k] for k in ("handle", "incarnationId", "worktreeId"))
                and item["connected"] and not item["orphaned"]
                and item["tabId"] + ":" + item["leafId"] == t["paneKey"]]
        check(len(live) == 1, "Fixture terminal gone or replaced")
        frame = self.call("terminal", "read", "--terminal", t["handle"], "--screen")["terminal"]
        check(frame["handle"] == t["handle"] and frame["status"] != "exited", "Unexpected terminal")
        draft = frame.get("draft")
        known_note = (self.notes and draft in ("Add notes", "WEBP") and frame["tail"]
                      and "clear notes | enter to submit answer" in frame["tail"][-1])
        if frame["source"] != "screen" or frame["status"] != "running" or (draft and not known_note):
            check(polling, "Screen unavailable")
            return None
        return frame

    def wait(self, predicate, why):
        deadline = time.monotonic() + 30
        while time.monotonic() < deadline:
            frame = self.screen(polling=True)
            if frame and predicate(frame):
                return frame
            time.sleep(.25)
        raise TimeoutError(self.name + ": " + why)

    def menu(self, cursor):
        def matches(frame):
            menu = parse(self.name, frame)
            options = tuple((o["label"], o["description"]) for o in self.question["options"])
            return (menu and menu.question == self.question["question"]
                    and menu.cursor == cursor and menu.options == options)
        return self.wait(matches, "expected menu unavailable")

    def key(self, frame, key):
        # One-use frame, invalidated even if delivery is uncertain. No retry.
        check(key in ("1", "2", "3", "enter", "\x1b[B", "\t", "WEBP", "fixture-follow-up"), "Unknown key")
        token = (tuple(frame["tail"]), frame.get("draft"))
        check(token not in self.used, "Duplicate action")
        self.used.add(token)
        latest = self.screen()
        check((tuple(latest["tail"]), latest.get("draft")) == token, "Stale screen")
        args = ["--enter"] if key == "enter" else ["--text", key]
        if key == "fixture-follow-up":
            args.append("--enter")
        self.call("terminal", "send", "--terminal", self.term["handle"], *args)

    def received(self, answer, follow=False):
        expected = ("followed " if follow else "received ") + answer
        self.wait(lambda f: any(expected in x for x in f["tail"]), "no visible reply")
        result = [answer] if self.name == "codex" else expected
        check(len(self.answers) == 1 + int(follow) and self.answers[-1] == result, "Wrong provider receipt")

    def single(self, interactive):
        frame = self.menu(-1 if self.name == "opencode" else 0)
        menu = parse(self.name, frame)
        index = bubble(self.name, menu.question, [" · ".join(x) for x in menu.options], 1, interactive)
        if index is None:
            print("Cancelled", self.name)
            return
        answer = menu.options[index][0]
        if self.name != "opencode" and index == 1:
            self.key(frame, "\x1b[B")
            frame = self.menu(1)
        check(not self.answers, "Unexpected early submission")
        confirm = bubble(self.name, menu.question, ["提交 " + answer, "取消"], 0, interactive)
        if confirm != 0:
            print("Cancelled", self.name)
            return
        self.key(frame, str(index + 1) if self.name == "opencode" else "enter")
        self.received(answer)
        print("PASS", self.name, "bubble → native single choice → provider → reply")
        return answer


def mapped(call, seats, waiting, previous=None):
    targets = [dict(client=s.name, **{k: s.term[k] for k in
               ("handle", "incarnationId", "worktreeId", "paneKey")}) for s in seats]
    end = time.monotonic() + 25
    while True:
        data = dict(targets=targets, worktrees=call("worktree", "ps")["worktrees"],
                    terminals=call("terminal", "list")["terminals"])
        result = json.loads(subprocess.check_output(["node", str(Path(__file__).with_name("mapped_seats.cjs"))],
                            input=json.dumps(data), text=True, timeout=5))
        modes = [r and r["mode"] for r in result]
        if all(result) and all((r["mode"] == "wait" and r["attention"]) if s.name in waiting
                               else r["mode"] in ("done", "idle") for s, r in zip(seats, result)):
            ids = [r["id"] for r in result]
            check(len(set(ids)) == len(seats) and (previous is None or ids == previous), "Unstable seat IDs")
            print("PASS desktop", dict(zip(CLIENTS, modes)))
            return ids
        check(time.monotonic() < end, "Unexpected desktop states " + str(modes))
        time.sleep(.4)


def run(root, interactive):
    with ExitStack() as stack:
        env = {}
        prepared = {name: stack.enter_context(provider(root / name, name, localized=True, hook_env=env))
                    for name in ("claude", "opencode")}
        call, create = stack.enter_context(isolated_orca(root, fixture_env=env))
        # Check the shell got both local providers before starting an interactive client.
        verify = " && ".join('test "$' + k + '" = ' + shlex.quote(env[k])
                            for k in ("ANTHROPIC_BASE_URL", "OPENCODE_CONFIG", "CLAUDE_CONFIG_DIR"))
        probe = create("config", verify + " && echo CONFIG_OK; sleep 5")
        time.sleep(1)
        frame = call("terminal", "read", "--terminal", probe["handle"], "--screen")["terminal"]
        check("CONFIG_OK" in frame["tail"], "Local model configuration missing")
        seats = [Seat(stack, root, call, create, name, prepared=prepared.get(name)) for name in CLIENTS]
        for s in seats:
            s.menu(-1 if s.name == "opencode" else 0)
        waiting = set(CLIENTS)
        ids = mapped(call, seats, waiting)
        for seat in seats:
            answer = seat.single(interactive)
            if answer:
                waiting.remove(seat.name)
            mapped(call, seats, waiting, ids)
            if answer and not interactive:
                seat.key(seat.screen(), "fixture-follow-up")
                seat.received(answer, True)
                print("PASS", seat.name, "same-session follow-up")
                mapped(call, seats, waiting, ids)


if __name__ == "__main__":
    parser = argparse.ArgumentParser()
    parser.add_argument("--interactive", action="store_true")
    args = parser.parse_args()
    with tempfile.TemporaryDirectory(dir="/tmp", prefix="pri8-") as tmp:
        run(Path(tmp).resolve(), args.interactive)
