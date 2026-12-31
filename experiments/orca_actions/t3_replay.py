"""T3 Code 0.1.17 CLI + daemon and Codex with an isolated loopback Responses provider."""
import argparse
import json
import os
from pathlib import Path
import shutil
import signal
import socket
import subprocess
import tempfile
import time

from codex_peer import backend
from sandbox_orca import check

APP = Path(__file__).resolve().parents[2] / "apps/desktop"
BRIDGE = """
const assert=require('node:assert/strict')
const t3=require(process.argv[1]+'/sources/t3code/index.cjs')
const source=t3.create({options:{binary:{file:process.argv[2],args:[]},folders:[process.cwd()]},
  signal:AbortSignal.timeout(30000),checkVersion(v){assert.equal(v,'v0.1.17')}})
;(async()=>{
  const matches=(await source.snapshot(false)).filter(x=>x.url?.endsWith('/'+encodeURIComponent(process.argv[3])))
  assert.equal(matches.length,1)
  const id=matches[0].id
  const row=(await source.snapshot(true,id,id)).find(x=>x.id===id)
  assert.match(row.completionKey,/^[a-f0-9]{64}$/)
  assert.equal(row.reply,'fixture')
  assert.equal(row.prompt.kind,'follow')
  const answer={id,token:row.prompt.token,indices:[],text:'Follow up'}
  assert.ok((await source.answer(answer)).ok)
  assert.ok(!(await source.answer(answer)).ok)
})()
"""


def run(root, cli, model):
    work = root/"sample"
    work.mkdir()
    env = dict(PATH=os.environ["PATH"],HOME=str(root),TMPDIR=str(root),USER="fixture",SHELL="/bin/sh",
               CODEX_HOME=str(root/".codex"),T3CODE_HOME=str(root/".t3"),XDG_CONFIG_HOME=str(root/".config"))

    def command(*args):
        result = subprocess.run(args,cwd=work,env=env,capture_output=True,text=True,timeout=35)
        check(result.returncode==0,"Failed "+Path(args[0]).name+" operation")
        return result.stdout

    check(command(cli,"--version").strip()=="t3 v0.1.17","Unexpected T3 version")
    command("git","init","-q")
    command("git","-c","user.email=test@example.invalid","-c","user.name=lab","commit","-qm","fixture","--allow-empty")
    with backend(root/".codex",direct=True):
        with socket.socket() as address:
            address.bind(("127.0.0.1",0))
            port = str(address.getsockname()[1])
        server = subprocess.Popen([cli,"--host","127.0.0.1","--port",port,"--no-browser",
                                   "--auto-bootstrap-project-from-cwd"],env=env,cwd=work,
                                  stdout=subprocess.DEVNULL,stderr=subprocess.DEVNULL,start_new_session=True)
        try:
            time.sleep(5)
            check(server.poll() is None,"T3 failed to start")
            launch=json.loads(command(cli,"thread","start",str(work),"Hello","--provider","codex","--model",model,
                                      "--title","Format","--json"))
            thread=launch["threadId"]

            def completed(previous=None):
                for _ in range(10):
                    time.sleep(1)
                    detail=json.loads(command(cli,"thread","show",thread,"--messages","1","--json"))
                    data=detail["thread"]
                    if data["status"]=="completed" and data["latestRunId"]!=previous:
                        check(detail["messages"][-1]["text"]=="fixture","Wrong test reply")
                        return data["latestRunId"]
                raise TimeoutError("No completed run")

            first=completed()
            command(shutil.which("node"),"-e",BRIDGE,str(APP),cli,thread)
            completed(first)
            print("PASS T3: fixture reply, follow-up, stale click rejected, new completed run")
        finally:
            if server.poll() is None:
                os.killpg(server.pid,signal.SIGTERM)
                try:
                    server.wait(7)
                except subprocess.TimeoutExpired:
                    os.killpg(server.pid,signal.SIGKILL)
                    server.wait()


if __name__=="__main__":
    parser=argparse.ArgumentParser()
    parser.add_argument("--cli",default=shutil.which("t3"))
    parser.add_argument("--model",default="gpt-6.1-terra",help="Advertised id for the local fixture")
    args=parser.parse_args()
    check(args.cli and shutil.which("codex"),"T3 and Codex required")
    with tempfile.TemporaryDirectory(dir="/tmp",prefix="pri-t3-") as tmp:
        run(Path(tmp).resolve(),str(Path(args.cli).resolve()),args.model)
