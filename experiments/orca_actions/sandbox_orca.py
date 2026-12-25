"""Shared disposable macOS Orca runtime for interaction experiments."""
from contextlib import contextmanager
import json
import os
from pathlib import Path
import shutil
import signal
import subprocess
import time


def check(ok, what):
    if not ok:
        raise RuntimeError(what)


@contextmanager
def isolated_orca(root, *, fixture_env=None):
    # No inherited pane, pairing code, account, agent or user profile.
    env = dict(HOME=str(root), TMPDIR=str(root), PATH=os.environ["PATH"],
               SHELL="/bin/zsh", USER=os.environ["USER"],
               ORCA_USER_DATA_PATH=str(root / "data"), ORCA_SERVE_RUNTIME="orcad")
    if fixture_env:
        check(all(k.startswith(("CLAUDE_", "ANTHROPIC_", "OPENCODE_", "DISABLE_", "npm_", "BUN_"))
                  for k in fixture_env), "Unexpected fixture environment")
        env.update(fixture_env)
    cli = shutil.which("orca")
    check(cli, "Orca CLI required")
    project = root / "sample"
    project.mkdir()
    for args in (["init", "-q"], ["-c", "user.name=Fixture", "-c", "user.email=test@example.invalid",
                                  "commit", "-q", "--allow-empty", "-m", "Fixture"]):
        subprocess.run(["git", *args], cwd=project, env=env, check=True)
    # Pairing data must never enter stdout, the repo or a captured CI log.
    server = subprocess.Popen([cli, "serve", "--bind", "127.0.0.1", "--refuse-public"],
                              cwd=root, env=env, start_new_session=True,
                              stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)

    def request(*args):
        result = subprocess.run([cli, *args, "--json"], cwd=root, env=env, timeout=15,
                                stdout=subprocess.PIPE, stderr=subprocess.DEVNULL)
        return json.loads(result.stdout)

    def ensure_private():
        check(server.poll() is None, "Temporary server stopped")
        status = request("status").get("result", {})
        pid = status.get("app", {}).get("pid")
        check(pid and os.getpgid(pid) == server.pid, "Refusing to access another Orca runtime")
        return status["runtime"]["appVersion"]

    def call(*args, failure=None):
        ensure_private()
        response = request(*args)
        if failure:
            check(not response["ok"] and response["error"]["code"] == failure,
                  "Unexpected rejection behavior for " + args[1])
            return
        check(response["ok"], "Failed " + " ".join(args[:2]) + " (" + response.get("error", {}).get("code", "") + ")")
        return response["result"]

    terminals = []
    try:
        deadline = time.monotonic() + 160
        while time.monotonic() < deadline:
            check(server.poll() is None, "Isolated orcad unavailable")
            status = request("status").get("result", {})
            if status.get("runtime", {}).get("reachable") and status["app"].get("pid"):
                break
            time.sleep(.5)
        else:
            raise TimeoutError("Isolated runtime not ready")
        print("Orca", ensure_private())
        check(not call("repo", "list")["repos"], "Expected a fresh profile")
        call("repo", "add", "--path", str(project))

        def open_terminal(name, command):
            term = call("terminal", "create", "--worktree", "path:" + str(project),
                        "--title", name, "--command", command)["terminal"]
            terminals.append(term["handle"])
            return term

        yield call, open_terminal
    finally:
        for handle in reversed(terminals):
            try:
                call("terminal", "close", "--terminal", handle)
            except Exception:
                print("Terminal cleanup deferred to isolated server shutdown")
        if server.poll() is None:
            os.killpg(server.pid, signal.SIGINT)
            try:
                server.wait(timeout=8)
            except subprocess.TimeoutExpired:
                os.killpg(server.pid, signal.SIGKILL)
                server.wait()
