"""Three real MCP clients in a private Orca with a scripted loopback model."""
import argparse
from contextlib import ExitStack
import json
import os
from pathlib import Path
import shutil
import subprocess
import tempfile
import time

from codex_peer import backend
from terminal_lab import REPO, Seat, bubble
from native_fixture import provider
from sandbox_orca import isolated_orca, check

APP = REPO / "apps/desktop"
NODE = shutil.which("node")
# Route only the three read-only operations to snapshots of the disposable runtime.
REPLAY = """
const {dispatch}=require('../../experiments/orca_actions/mcp/replay.cjs')
const {input,data}=JSON.parse(require('fs').readFileSync(0,'utf8'))
dispatch(input,undefined,{run: async(...args)=>{
  const response=data[args.join(' ')]
  if(!response)throw Error('Unexpected operation')
  return response
}}).then(v=>process.stdout.write(JSON.stringify(v)))
"""


def run(root, interactive=False):
    with ExitStack() as stack:
        env = {}
        tool = [NODE, str(REPO / "experiments/orca_actions/mcp/ask.cjs")]
        prepared = {name: stack.enter_context(provider(root / name, name, hook_env=env, mcp=tool))
                    for name in ("claude","opencode")}
        _, cmd, results = stack.enter_context(backend(root / "codex", direct=True, multi=True, mcp=tool))
        prepared["codex"] = ("exec " + cmd, results)
        call, create = stack.enter_context(isolated_orca(root, fixture_env=env))

        def dispatch(**args):
            data = {"status": dict(runtime=dict(reachable=True, appVersion=call("status")["runtime"]["appVersion"])),
                    "worktree ps": call("worktree", "ps"), "terminal list": call("terminal", "list")}
            payload = dict(input=dict(source="orca", summaries=True, questions=True, **args), data=data)
            result = subprocess.check_output([NODE, "-e", REPLAY], cwd=APP,
                env=dict(HOME=str(root), PATH=os.environ["PATH"]), input=json.dumps(payload), text=True, timeout=8)
            return json.loads(result)

        probe = create("check", 'test "$ANTHROPIC_BASE_URL" = '+env["ANTHROPIC_BASE_URL"]+
                       ' && test "$OPENCODE_CONFIG" = '+str(root / "opencode/opencode.json")+
                       ' && echo CONFIG_OK; sleep 5')
        time.sleep(1)
        check("CONFIG_OK" in call("terminal", "read", "--terminal", probe["handle"], "--screen")["terminal"]["tail"],
              "Missing fixture config")
        seats = {name: Seat(stack, root, call, create, name, prepared=spec) for name,spec in prepared.items()}
        # Claude discovers MCP tools asynchronously after opening the composer.
        # Start the synthetic turn only after the private CLI is at an empty prompt.
        claude = seats["claude"]
        frame = claude.wait(lambda f: any(x.strip()=="❯" for x in f["tail"]), "No Claude composer")
        time.sleep(2)
        check(claude.screen()["handle"] == frame["handle"], "Claude terminal changed")
        call("terminal", "send", "--terminal", claude.term["handle"], "--text", "pri-fixture", "--enter")
        deadline = time.monotonic() + 65
        while seats:
            rows = [s for s in dispatch()["seats"] if s.get("prompt")]
            if not rows:
                if time.monotonic() > deadline:
                    raise TimeoutError("No desktop question for " + ", ".join(seats))
                time.sleep(.3)
                continue
            for row in rows:
                name = row["agent"]
                check(name in seats and row["mode"] == "wait", "No unique seat")
                seat = seats.pop(name)
                prompt = row["prompt"]
                check(prompt["options"] == ["PNG", "JPG"] and prompt["multiple"], "Unexpected tool call")
                indices = bubble(name, prompt["question"], prompt["options"], [0, 1], interactive)
                if not indices:
                    print("Cancelled", name)
                    continue
                labels = [prompt["options"][i] for i in indices]
                expected = "+".join(labels)
                answer = dict(id=row["id"], token=prompt["token"], indices=indices)
                check(dispatch(answer=answer)["ok"], "Answer not received")
                if name == "codex":
                    seat.wait(lambda f:any("received " + expected in x for x in f["tail"]), "no reply")
                    check(seat.answers == [labels], "Incorrect result")
                else:
                    seat.received(expected)
                check(not dispatch(answer=answer)["ok"], "Repeated answer")
                print("PASS", name, "→ ask_student → desktop adapter → Godot → MCP result → original TUI")


if __name__ == "__main__":
    parser = argparse.ArgumentParser()
    parser.add_argument("--interactive",action="store_true")
    args = parser.parse_args()
    with tempfile.TemporaryDirectory(dir="/tmp",prefix="pri8-") as folder:
        run(Path(folder).resolve(), args.interactive)
