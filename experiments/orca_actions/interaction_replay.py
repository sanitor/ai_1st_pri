"""Real clients and production bridge, only in our disposable loopback lab."""
import argparse
import hashlib
import json
from contextlib import ExitStack
from pathlib import Path
import tempfile
import time

from native_fixture import provider
from native_replay import dispatch
from sandbox_orca import check, isolated_orca
from terminal_lab import Seat


def exercise(call, seat, permission, reject):
    target = {seat.term["handle"]}
    row, = [r for r in dispatch(call,set())["seats"] if r["agent"] == seat.name]

    def prompt(kind):
        for _ in range(4):
            rows = dispatch(call,target,hover=row["id"])["seats"]
            action = next(r for r in rows if r["id"] == row["id"]).get("prompt", {})
            if action.get("kind") == kind:
                return dict(id=row["id"],token=action["token"],indices=[])
            time.sleep(.4)
        raise RuntimeError(seat.name + " missing " + kind)

    if permission:
        answer = prompt("create")
        answer["indices"] = [int(reject)]
    else:
        answer = prompt("question")
        answer["text"] = "保留透明 WEBP" if seat.name != "codex" else "保留透明\nWEBP"
    result = dispatch(call,target,answer=answer)
    print(seat.name,"answer",result)
    check(result.get("ok"), "No observed receipt")
    check(not dispatch(call,target,answer=answer)["ok"], "Duplicate accepted")
    if permission:
        return
    if seat.name == "codex":
        check(seat.answers == [["None of the above","user_note: 保留透明\nWEBP"]], "Missing note")
    else:
        seat.received("WEBP")
    follow = prompt("follow")
    follow["text"] = "第一行\nfixture-follow-up"
    result = dispatch(call,target,answer=follow)
    print(seat.name,"follow",result)
    check(result.get("ok"), "No follow-up receipt")
    expected = "None of the above" if seat.name=="codex" else "WEBP"
    seat.wait(lambda f:any("followed "+expected in x for x in f["tail"]), "No follow-up response")
    check(len(seat.answers)==2,"Wrong reply count")
    check(not dispatch(call,target,answer=follow)["ok"],"Stale follow-up accepted")


def queued(root):
    from codex_peer import backend
    with ExitStack() as stack:
        call,create = stack.enter_context(isolated_orca(root))
        _,command,answers = stack.enter_context(backend(root/"queue",direct=True,queued=True))
        seat = Seat(stack,root,call,create,"codex","async",prepared=("exec "+command,answers))
        seat.wait(lambda f:any("⇧← to answer" in x for x in f["tail"]), "Missing queued question")
        target = {seat.term["handle"]}
        def with_hook(*args):
            result = call(*args)
            if args[:2]==("worktree","ps"):
                # The disposable profile has no managed-account hook. Replay
                # only its metadata. All reads and gestures use the real TUI.
                agent, = result["worktrees"][0]["agents"]
                agent.update(state="waiting",agentWait={"source":"title"},toolName="request_user_input_async",
                             toolInput="请选择格式",stateStartedAt=123)
            return result
        row, = dispatch(with_hook,set())["seats"]
        shown, = dispatch(with_hook,target,hover=row["id"])["seats"]
        check(shown.get("prompt",{}).get("options")==["图片 PNG","文档 PDF"],"Missing preview")
        check(any("⇧← to answer" in x for x in seat.screen()["tail"]),"Hover opened queue")
        answer = dict(id=row["id"],token=shown["prompt"]["token"],indices=[1])
        result = dispatch(with_hook,target,answer=answer)
        print("Async receipt",result,answers)
        check(result.get("ok") and answers==["文档 PDF"],"Missing or incorrect answer")
        check(not dispatch(with_hook,target,answer=answer)["ok"],"Stale answer accepted")
        print("PASS Codex queued question, read-only hover, one selection")


def history(root, text="fixture-follow-up"):
    from codex_peer import backend
    with ExitStack() as stack:
        call, create = stack.enter_context(isolated_orca(root))
        _, command, answers = stack.enter_context(backend(root/"long", direct=True, long_reply=True))
        seat = Seat(stack,root,call,create,"codex","text",prepared=("exec "+command,answers))
        seat.menu(0)
        handle = seat.term["handle"]
        call("terminal","send","--terminal",handle,"--enter")
        seat.wait(lambda f:any("Example line 99" in x for x in f["tail"]), "No long reply")
        time.sleep(1)
        call("terminal","send","--terminal",handle,"--text","\x1b[5~")
        time.sleep(.6)
        seat.wait(lambda f:"enter/esc latest" in f["tail"][-1], "History mode not detected")
        target = {handle}
        row, = dispatch(call,set())["seats"]
        shown, = dispatch(call,target,hover=row["id"])["seats"]
        check(shown.get("prompt",{}).get("kind")=="follow","Follow-up missing")
        check("enter/esc latest" in seat.screen()["tail"][-1],"Hover changed scroll position")
        answer = dict(id=row["id"],token=shown["prompt"]["token"],indices=[],text=text)
        result = dispatch(call,target,answer=answer)
        check(result.get("ok"),"Follow-up rejected")
        seat.wait(lambda f:any("followed PNG" in x for x in f["tail"]), "No follow-up response")
        check(len(answers)==2,"Unexpected turn count")
        print("PASS long reply, read-only hover and one follow-up")


def race(root):
    with ExitStack() as stack:
        call,create = stack.enter_context(isolated_orca(root))
        first = Seat(stack,root,call,create,"codex","race")
        other = Seat(stack,root,call,create,"codex","sibling")
        first.menu(0)
        untouched = other.menu(0)
        target = {first.term["handle"]}
        term = [first.term["worktreeId"],first.term["paneKey"]]
        seat_id = hashlib.sha256(json.dumps(term,separators=(",",":")).encode()).hexdigest()
        rows = dispatch(call,target,hover=seat_id)["seats"]
        row, = [s for s in rows if s["id"]==seat_id]
        check(len(rows)==2 and "prompt" in row,"Expected two isolated sessions")
        answer = dict(id=seat_id,token=row["prompt"]["token"],indices=[1])
        call("terminal","send","--terminal",first.term["handle"],"--enter")
        first.received("PNG")
        def forbid_input(*args):
            check(args[:2] != ("terminal","send"),"Attempted stale input")
            return call(*args)
        check(not dispatch(forbid_input,target,answer=answer)["ok"],"Stale answer accepted")
        check(other.menu(0)["tail"]==untouched["tail"] and not other.answers,"Sibling changed")
        print("PASS original answered first, no stale write, second Codex unchanged")


def run(root, permission=False, reject=False):
    with ExitStack() as stack:
        env = {}
        names = ["claude"] if permission else ["claude","opencode"]
        prepared = {n:stack.enter_context(provider(root/n,n,permission=permission,hook_env=env)) for n in names}
        call,create = stack.enter_context(isolated_orca(root,fixture_env=env))
        verify = 'test "$ANTHROPIC_BASE_URL" = '+env["ANTHROPIC_BASE_URL"]
        if not permission:
            verify += ' && test "$OPENCODE_CONFIG" = '+env["OPENCODE_CONFIG"]
        probe = create("check",verify+" && echo CONFIG_OK; sleep 8")
        time.sleep(1)
        check("CONFIG_OK" in call("terminal","read","--terminal",probe["handle"],"--screen")["terminal"]["tail"],
              "Missing fixture config")
        seats = [Seat(stack,root,call,create,n,"permission" if permission else "text",prepared=p)
                 for n,p in prepared.items()]
        if not permission:
            seats.insert(0,Seat(stack,root,call,create,"codex","text"))
        for seat in seats:
            marker = "Do you want to create" if permission else "2. JPG"
            seat.wait(lambda f:any(marker in x for x in f["tail"]),"Missing native prompt")
            exercise(call,seat,permission,reject)
            if permission:
                file = root/"sample"/"claude-fixture.txt"
                check(not file.exists() if reject else file.read_text()=="fixture","Unexpected file outcome")
            print("PASS",seat.name,"permission" if permission else "custom + follow")


if __name__=="__main__":
    parser=argparse.ArgumentParser()
    parser.add_argument("--queued",action="store_true")
    parser.add_argument("--history",action="store_true")
    parser.add_argument("--race",action="store_true")
    parser.add_argument("--permission",choices=["allow","reject"])
    args=parser.parse_args()
    with tempfile.TemporaryDirectory(dir="/tmp",prefix="pri89-") as tmp:
        if args.queued:
            queued(Path(tmp).resolve())
        elif args.history:
            history(Path(tmp).resolve())
        elif args.race:
            race(Path(tmp).resolve())
        else:
            run(Path(tmp).resolve(),bool(args.permission),args.permission=="reject")
