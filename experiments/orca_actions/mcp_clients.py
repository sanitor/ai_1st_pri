"""Local MCP discovery in disposable Orca terminals. No model request or real config."""
from hashlib import sha256
import json
import os
from pathlib import Path
import shlex
import subprocess
import sys
import tempfile
import time

from sandbox_orca import check, isolated_orca

SCRIPT = str(Path(__file__).resolve())


def fingerprint(handle):
    return sha256(handle.encode()).hexdigest() if handle else "missing"


def server(folder):
    # Test only. Record the transport handshake, never the client's payload.
    for line in sys.stdin:
        msg = json.loads(line)
        method = msg.get("method")
        if "id" not in msg:
            continue
        reply = {"jsonrpc": "2.0", "id": msg["id"]}
        if method == "initialize":
            (folder / "started").write_text(fingerprint(os.getenv("ORCA_TERMINAL_HANDLE")))
            reply["result"] = dict(protocolVersion=msg["params"]["protocolVersion"],
                                   capabilities={"tools": {}}, serverInfo=dict(name="pri", version="1.0.0"))
        elif method == "tools/list":
            (folder / "listed").touch()
            reply["result"] = {"tools": [dict(name="pri_test", description="Local routing test",
                                              inputSchema={"type": "object", "properties": {}})]}
        elif method == "tools/call" and msg["params"]["name"] == "pri_test":
            reply["result"] = {"content": [{"type": "text", "text": "fixture"}]}
        elif method == "ping":
            reply["result"] = {}
        else:
            reply["error"] = {"code": -32601, "message": "Unsupported fixture method"}
        print(json.dumps(reply), flush=True)


def codex(env, folder):
    with subprocess.Popen(["codex", "app-server"], cwd=folder, env=env, stdin=subprocess.PIPE,
                          stdout=subprocess.PIPE, stderr=subprocess.DEVNULL, text=True) as proc:
        def rpc(method, params):
            proc.stdin.write(json.dumps(dict(method=method, id=method, params=params)) + "\n")
            proc.stdin.flush()
            for line in proc.stdout:
                msg = json.loads(line)
                if msg.get("id") == method:
                    return msg["result"]
            raise EOFError()

        try:
            rpc("initialize", {"clientInfo": {"name": "pri_probe", "version": "1"},
                               "capabilities": {"experimentalApi": True}})
            proc.stdin.write('{"method":"initialized"}\n')
            thread = rpc("thread/start", dict(cwd=str(folder), sandbox="read-only", approvalPolicy="never"))
            rpc("mcpServerStatus/list", {})
            result = rpc("mcpServer/tool/call", dict(threadId=thread["thread"]["id"], server="pri",
                                                     tool="pri_test", arguments={}))
            if result["content"][0]["text"] == "fixture":
                (folder / "called").touch()
        finally:
            proc.terminate()


def client(name, folder):
    handle = os.getenv("ORCA_TERMINAL_HANDLE", "")
    (folder / "parent").write_text(fingerprint(handle))
    env = dict(HOME=str(folder), CODEX_HOME=str(folder), CLAUDE_CONFIG_DIR=str(folder / ".claude"),
               XDG_CONFIG_HOME=str(folder / "config"), XDG_DATA_HOME=str(folder / "data"),
               XDG_CACHE_HOME=str(folder / "cache"), ORCA_TERMINAL_HANDLE=handle,
               PATH=os.environ["PATH"], SHELL="/bin/sh", USER="fixture", TMPDIR=str(folder),
               CLAUDE_CODE_DISABLE_NONESSENTIAL_TRAFFIC="1", DISABLE_AUTOUPDATER="1",
               OPENCODE_DISABLE_MODELS_FETCH="true", OPENCODE_DISABLE_AUTOUPDATE="true")
    command = [sys.executable, SCRIPT, "--server", str(folder)]
    if name == "codex":
        (folder / "config.toml").write_text("[mcp_servers.pri]\ncommand = " + json.dumps(command[0]) +
                                          "\nargs = " + json.dumps(command[1:]) +
                                          '\nenv_vars = ["ORCA_TERMINAL_HANDLE"]\n')
        codex(env, folder)
    else:
        if name == "claude":
            subprocess.run(["claude", "mcp", "add", "--scope", "local", "pri", "--", *command],
                           env=env, cwd=folder, check=True, timeout=15)
            args = ["claude", "mcp", "list"]
        else:
            config = folder / "opencode.json"
            config.write_text(json.dumps({"mcp": {"pri": {"type": "local", "command": command}}}))
            env["OPENCODE_CONFIG"] = str(config)
            args = ["opencode", "mcp", "list", "--pure"]
        subprocess.run(args, env=env, cwd=folder, timeout=25, check=True)


def run(root):
    with isolated_orca(root) as (_, create):
        targets = {}
        for name in ("codex", "claude", "opencode"):
            folder = root / name
            folder.mkdir(mode=0o700)
            command = shlex.join([sys.executable, SCRIPT, "--client", str(folder)])
            term = create(name, "exec " + command)
            targets[folder] = fingerprint(term["handle"])
        deadline = time.monotonic() + 48
        while not all((folder / "finished").exists() for folder in targets) and time.monotonic() < deadline:
            time.sleep(.25)
        for folder, expected in targets.items():
            def matches(file):
                path = folder / file
                return path.exists() and bool(expected) and path.read_text() == expected
            print(folder.name, "terminal identity:", matches("parent"), "initialize:", (folder / "started").exists(),
                  "MCP identity:", matches("started"), "tools/list:", (folder / "listed").exists(),
                  "tool call:", (folder / "called").exists() if folder.name == "codex" else "not attempted")
            check((folder / "finished").exists(), "Client timed out")
            check(expected != "missing" and matches("parent") and matches("started") and
                  (folder / "listed").exists(), "Missing MCP handshake or incorrect seat")
            if folder.name == "codex":
                check((folder / "called").exists(), "Missing tool result")


if __name__ == "__main__":
    if len(sys.argv) == 1:
        with tempfile.TemporaryDirectory(dir="/tmp", prefix="pri-mcp.") as tmp:
            run(Path(tmp).resolve())
    elif sys.argv[1] == "--server":
        server(Path(sys.argv[2]))
    elif sys.argv[1] == "--client":
        path = Path(sys.argv[2])
        try:
            client(path.name, path)
        finally:
            (path / "finished").touch()
            time.sleep(65)
