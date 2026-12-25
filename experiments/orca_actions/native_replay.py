"""Exercise the production terminal adapter only against private native menus."""
import argparse
from contextlib import ExitStack
import json
from pathlib import Path
import subprocess
import tempfile
import time

from native_fixture import provider
from format_question import format_question
from sandbox_orca import isolated_orca, check
from terminal_lab import REPO, Seat, bubble

# All CLI calls go through isolated_orca, including rechecks between gestures.
BRIDGE = """
const {dispatch}=require('./sources/host.cjs')
const lines=require('node:readline').createInterface({input:process.stdin})
const pending=[]
function run(...args){
  return new Promise(resolve=>{
    pending.push(resolve)
    console.log(JSON.stringify({args}))
  })
}
lines.on('line',line=>{
  const data=JSON.parse(line)
  if(pending.length)return pending.shift()(data)
  dispatch(data,undefined,{run}).then(reply=>{
    console.log(JSON.stringify({reply}))
    lines.close()
  }).catch(()=>process.exit(2))
})
"""


def dispatch(call, allowed, **input):
    with subprocess.Popen(["node", "-e", BRIDGE], cwd=REPO / "apps/desktop", text=True,
                          stdin=subprocess.PIPE, stdout=subprocess.PIPE) as child:
        try:
            payload = dict(source="orca", summaries=True, terminalQuestions=True, **input)
            while True:
                print(json.dumps(payload), file=child.stdin, flush=True)
                packet = json.loads(child.stdout.readline())
                if "reply" in packet:
                    return packet["reply"]
                args = packet["args"]
                if args[:2] in (["terminal","read"],["terminal","send"]):
                    check(args[2]=="--terminal" and args[3] in allowed, "Unexpected terminal")
                else:
                    check(args in (["status"],["worktree","ps"],["worktree","ps","--agent-wait"],
                                   ["terminal","list"]), "Unexpected operation")
                payload = call(*args)
        finally:
            child.stdin.close()
            if child.poll() is None:
                child.terminate()


def run(root, multi, interactive, wrapped):
    localized = "wrapped" if wrapped else not multi
    with ExitStack() as stack:
        env = {}
        prepared = {name: stack.enter_context(provider(root / name,name,multi=multi,
                    localized=localized,hook_env=env)) for name in ("claude","opencode")}
        call, create = stack.enter_context(isolated_orca(root,fixture_env=env))
        probe = create("check", 'test "$ANTHROPIC_BASE_URL" = '+env["ANTHROPIC_BASE_URL"]+
                       ' && test "$OPENCODE_CONFIG" = '+env["OPENCODE_CONFIG"]+' && echo CONFIG_OK; sleep 8')
        time.sleep(1)
        check("CONFIG_OK" in call("terminal","read","--terminal",probe["handle"],"--screen")["terminal"]["tail"],
              "Missing fixture config")
        seats = [Seat(stack,root,call,create,name,"multi" if multi else "single",prepared=cmd)
                 for name,cmd in prepared.items()]
        if not multi:
            seats.insert(0,Seat(stack,root,call,create,"codex","wrapped" if wrapped else "single"))
        for seat in seats:
            seat.wait(lambda f:any("2. " in line and "JPG" in line for line in f["tail"]), "Missing menu")
        for seat in seats:
            target={seat.term["handle"]}
            # A painted menu may precede the waiting hook. Retry reads only.
            deadline=time.monotonic()+10
            while True:
                listing=dispatch(call,set())["seats"]
                matches=[r for r in listing if r["agent"]==seat.name]
                check(len(matches)<=1,"Ambiguous fixture seat")
                if matches:
                    row=matches[0]
                    rows=dispatch(call,target,hover=row["id"])["seats"]
                    prompt=next((r.get("prompt") for r in rows if r["id"]==row["id"]),None)
                    if prompt:
                        break
                if time.monotonic()>=deadline:
                    raise TimeoutError(seat.name+": no actionable menu")
                time.sleep(.25)
            expected=format_question(localized)["options"]
            check(prompt["options"]==[o["label"]+" · "+o["description"] for o in expected],
                  seat.name+": option text mismatch")
            check(prompt["multiple"]==multi and len(prompt["options"])==2,"Wrong menu")
            indices=bubble(seat.name,prompt["question"],prompt["options"],[0,1] if multi else [1],
                           interactive,single=not multi)
            if not indices:
                continue
            answer=dict(id=row["id"],token=prompt["token"],indices=indices)
            reply=dispatch(call,target,answer=answer)
            print(seat.name,"multiple" if multi else "single",reply)
            check(reply.get("ok"),"Terminal did not leave the question")
            seat.received("+".join(["PNG","JPG"][i] for i in indices))
            check(not dispatch(call,target,answer=answer)["ok"],"Repeat accepted")
            print("PASS",seat.name,"native answer and stale click")


if __name__ == "__main__":
    parser=argparse.ArgumentParser()
    parser.add_argument("--multi",action="store_true")
    parser.add_argument("--interactive",action="store_true")
    parser.add_argument("--wrapped",action="store_true")
    args=parser.parse_args()
    with tempfile.TemporaryDirectory(dir="/tmp",prefix="pri8-") as tmp:
        run(Path(tmp).resolve(),args.multi,args.interactive,args.wrapped)
