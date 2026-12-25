# /// script
# requires-python = ">=3.9"
# dependencies = ["websockets==15.0.1"]
# ///
"""Two real Codex TUIs in isolated Orca, a local scripted Responses fixture and a second client."""
from contextlib import ExitStack, contextmanager
from format_question import format_question
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
import json
import os
from pathlib import Path
import shlex
import shutil
import subprocess
import tempfile
import threading
import time

from sandbox_orca import check, isolated_orca


class Fixture(BaseHTTPRequestHandler):
    def log_message(self, *args):
        pass

    def do_POST(self):
        request = json.loads(self.rfile.read(int(self.headers["Content-Length"])))
        self.send_response(200)
        self.send_header("Content-Type", "text/event-stream")
        self.end_headers()

        def event(kind, **data):
            payload = json.dumps(dict(type="response." + kind, **data))
            self.wfile.write(("data: " + payload + "\n\n").encode())

        # Codex may issue independent background requests for titles.
        tools = request.get("tools", [])
        inputs = request["input"]
        outputs = [i for i in inputs if i.get("type") == "function_call_output"
                   and i.get("call_id") == "call_format"]
        response_id = "resp_" + str(time.monotonic_ns())
        event("created", response=dict(id=response_id, status="in_progress"))
        if self.server.queued and inputs[-1].get("role")=="user" and inputs[-1]["content"][0].get("text")=="fixture":
            item = dict(type="function_call", name="request_user_input_async", call_id="call_format",
                        arguments=json.dumps(dict(questions=[dict(title="请选择格式",options=["图片 PNG","文档 PDF"])])), id="fc_format")
        elif tools and "fixture" in json.dumps(inputs[-1]) and not outputs:
            question = dict(id="format", **format_question(self.server.localized))
            if self.server.multi:
                question["question"] = "Choose formats (select all that apply)"
            item = dict(type="function_call", name="request_user_input", call_id="call_format",
                        arguments=json.dumps(dict(questions=[question])), id="fc_format")
            if self.server.mcp:
                item.update(namespace="mcp__pri", name="ask_student",arguments=json.dumps(dict(
                    question="Choose formats",options=["PNG","JPG"],multiple=True)))
        else:
            text = "fixture"
            if self.server.queued:
                # Leave the turn active while the question is pending.
                if "<send_user_message_question_reply>" in json.dumps(inputs[-1]):
                    self.server.answers.append(json.loads(inputs[-1]["content"][0]["text"].splitlines()[1])[0]["answer"])
                    self.server.resumed.set()
                elif outputs:
                    self.server.resumed.wait(90)
                    return
            elif outputs:
                if self.server.mcp:
                    parts = outputs[-1]["output"]
                    answer = json.loads(parts[-1]["text"])["answers"]
                else:
                    answer = json.loads(outputs[-1]["output"])["answers"]["format"]["answers"]
                self.server.answers.append(answer)
                follow = "fixture-follow-up" in json.dumps(inputs[-1])
                text = ("followed " if follow else "received ") + ("+".join(answer) if self.server.multi else answer[0])
                if self.server.long_reply and not follow:
                    text += "\n" + "\n".join(f"Example line {i}" for i in range(100))
            item = dict(type="message", role="assistant", id="msg_fixture",
                        content=[dict(type="output_text", text=text)])
        event("output_item.added", output_index=0, item=item)
        event("output_item.done", output_index=0, item=item)
        event("completed", response=dict(id=response_id, status="completed", output=[item]))


def wait_until(condition, why):
    end = time.monotonic() + 12
    while time.monotonic() < end:
        if condition():
            return
        time.sleep(.15)
    raise TimeoutError(why)


@contextmanager
def backend(root, localized=False, direct=False, multi=False, mcp=None, long_reply=False, queued=False):
    root.mkdir(mode=0o700)
    env = dict(HOME=str(root), TMPDIR=str(root), CODEX_HOME=str(root),
               SHELL="/bin/sh", PATH=os.environ["PATH"], USER="fixture", TERM="xterm-256color")
    sock = root / "app.sock"
    server = ThreadingHTTPServer(("127.0.0.1", 0), Fixture)
    server.localized = localized
    server.queued = queued
    server.resumed = threading.Event()
    server.long_reply = long_reply
    server.multi = multi
    server.mcp = mcp
    server.answers = []
    threading.Thread(target=server.serve_forever, daemon=True).start()
    (root / "config.toml").write_text(f'''model = "{'gpt-6.3-astra' if queued else 'gpt-5.4'}"
model_provider = "fixture"
[model_providers.fixture]
name = "fixture"
base_url = "http://127.0.0.1:{server.server_port}/v1"
wire_api = "responses"
[features]
default_mode_request_user_input = true
''')
    codex = shutil.which("codex")
    prefix = ["env", "-i", *(k + "=" + v for k, v in env.items()), codex]
    if queued:
        prefix.append("--no-daemon")
    if direct:
        try:
            # Only trust the empty Git repository created by isolated_orca.
            with (root / "config.toml").open("a") as config:
                config.write(f'\n[projects."{root.parent / "sample"}"]\ntrust_level = "trusted"\n')
            command = shlex.join([*prefix, "fixture"])
            if mcp:
                with (root / "config.toml").open("a") as config:
                    config.write("\n[mcp_servers.pri]\ncommand = " + json.dumps(mcp[0]) +
                                 "\nargs = " + json.dumps(mcp[1:]) +
                                 '\nenv_vars = ["ORCA_TERMINAL_HANDLE"]\n[mcp_servers.pri.env]\nHOME = ' +
                                 json.dumps(str(root.parent)) +
                                 '\n[mcp_servers.pri.tools.ask_student]\napproval_mode = "approve"\n')
                command = command.replace("env -i ", 'env -i ORCA_TERMINAL_HANDLE="$ORCA_TERMINAL_HANDLE" ', 1)
            yield None, command, server.answers
        finally:
            server.shutdown()
            server.server_close()
        return
    endpoint = "unix://" + str(sock)
    # No inherited user config, credentials, MCP services or external inference.
    with subprocess.Popen([codex, "app-server", "--listen", endpoint], cwd=root, env=env,
                          stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL) as process:
        try:
            wait_until(sock.is_socket, "Codex Unix socket unavailable")
            command = shlex.join([*prefix, "--remote", endpoint, "fixture"])
            yield sock, command, server.answers
        finally:
            process.terminate()
            try:
                process.wait(timeout=5)
            except subprocess.TimeoutExpired:
                process.kill()
            server.shutdown()
            server.server_close()


class Peer:
    def __init__(self, socket):
        self.socket = socket
        self.pending = []
        self.sequence = 0
        self.call("initialize", clientInfo=dict(name="pri_fixture", version="1"),
                  capabilities=dict(experimentalApi=True))
        self.send(method="initialized")

    def send(self, **message):
        self.socket.send(json.dumps(message))

    def wait(self, match):
        # A pending server request can be replayed before thread/resume returns.
        end = time.monotonic() + 10
        while True:
            for i, message in enumerate(self.pending):
                if match(message):
                    return self.pending.pop(i)
            self.pending.append(json.loads(self.socket.recv(timeout=max(0, end - time.monotonic()))))

    def call(self, method, **params):
        self.sequence += 1
        self.send(id=self.sequence, method=method, params=params)
        result = self.wait(lambda m: "method" not in m and m.get("id") == self.sequence)
        check("result" in result, "Codex rejected " + method)
        return result["result"]

    def question(self):
        # Each private backend belongs to exactly one launched TUI. Never infer
        # ownership from a working directory, screen text or the first listed ID.
        listing = self.call("thread/loaded/list")
        check(not listing["nextCursor"], "Truncated thread list")
        waiting = []
        for tid in listing["data"]:
            thread = self.call("thread/read", threadId=tid, includeTurns=False)["thread"]
            if "waitingOnUserInput" in thread["status"].get("activeFlags", []):
                waiting.append(tid)
        check(len(waiting) == 1, "Ambiguous or missing waiting thread")
        self.tid = waiting[0]
        self.call("thread/resume", threadId=self.tid, excludeTurns=True)
        request = self.wait(lambda m: m.get("method") == "item/tool/requestUserInput")
        params = request["params"]
        check(params["threadId"] == self.tid and params["turnId"] and params["itemId"],
              "Request identity missing")
        questions = params["questions"]
        check(len(questions) == 1 and not questions[0]["isSecret"], "Unsupported prompt")
        return request

    def completed(self, turn):
        message = self.wait(lambda m: m.get("method") == "turn/completed" and
                            m["params"]["threadId"] == self.tid and m["params"]["turn"]["id"] == turn)
        check(message["params"]["turn"]["status"] == "completed", "Turn did not complete")

    def answer(self, request, choices):
        q = request["params"]["questions"][0]
        labels = [o["label"] for o in q["options"]]
        check(choices and len(set(choices)) == len(choices) and all(x in labels for x in choices),
              "Unknown or repeated label")
        if len(choices) > 1:
            # No native multi-select flag. Only the explicitly scripted test opts in.
            check(q["id"] == "format" and q["question"] == "Choose formats (select all that apply)"
                  and labels == ["PNG", "JPG"], "Not the multi-answer fixture")
        self.send(id=request["id"], result={"answers": {q["id"]: {"answers": choices}}})
        self.wait(lambda m: m.get("method") == "serverRequest/resolved" and
                  m["params"]["threadId"] == self.tid and m["params"]["requestId"] == request["id"])
        self.completed(request["params"]["turnId"])

    def follow_up(self):
        info = self.call("thread/read", threadId=self.tid, includeTurns=False)["thread"]
        check(info["status"]["type"] == "idle", "Not idle")
        turn = self.call("turn/start", threadId=self.tid, input=[dict(type="text", text="fixture-follow-up")])
        self.completed(turn["turn"]["id"])


def run(root):
    from websockets.sync.client import unix_connect
    with ExitStack() as stack:
        backends = [stack.enter_context(backend(root / name, multi=name == "multi"))
                    for name in ("left", "right", "multi")]
        call, create = stack.enter_context(isolated_orca(root))
        seats = [create(name, cmd) for name, (_, cmd, _) in zip(("one", "two", "three"), backends)]
        check(seats[0]["worktreeId"] == seats[1]["worktreeId"], "Expected one worktree")

        def screen(seat):
            # Synthetic assertion only. No screen text is used for routing or answers.
            return "\n".join(call("terminal", "read", "--terminal", seat["handle"],
                                  "--screen")["terminal"]["tail"])

        def verify(seat):
            terms = call("terminal", "list")["terminals"]
            live = [t for t in terms if t["handle"] == seat["handle"] and t["connected"]
                    and not t["orphaned"] and t["worktreeId"] == seat["worktreeId"]
                    and t["incarnationId"] == seat["incarnationId"]
                    and t["tabId"] + ":" + t["leafId"] == seat["paneKey"]]
            check(len(live) == 1, "Orca pane replaced")
            agents = [a for w in call("worktree", "ps")["worktrees"]
                      if w["worktreeId"] == seat["worktreeId"] for a in w["agents"]
                      if a["paneKey"] == seat["paneKey"] and a["agentType"] == "codex"]
            return len(agents) == 1 and agents[0]["state"] in ("waiting", "blocked")

        peers, requests = [], []
        for seat, (sock, _, _) in zip(seats, backends):
            wait_until(lambda: verify(seat) and "Choose format" in screen(seat), "No TUI question")
            peer = Peer(stack.enter_context(unix_connect(path=str(sock), proxy=None)))
            peers.append(peer)
            requests.append(peer.question())
        check(len({p.tid for p in peers}) == 3, "Expected two threads")
        print("PASS three Orca waiting seats, separate Codex threads, late question replay")
        for i, choice in enumerate(["JPG", "PNG"]):
            check(verify(seats[i]), "Seat no longer waiting")
            peers[i].answer(requests[i], [choice])
            check(backends[i][2] == [[choice]], "Wrong model input")
            wait_until(lambda: "received " + choice in screen(seats[i]), "Answer absent from original TUI")
            if i == 0:
                check(verify(seats[1]) and not backends[1][2], "Other question changed")
        print("PASS both original terminals display their own answers without PTY input")
        check(verify(seats[2]) and not backends[2][2], "Multi-answer target changed")
        from terminal_lab import bubble
        question = requests[2]["params"]["questions"][0]
        options = question["options"]
        selected = bubble("codex", question["question"],
                          [o["label"] + " · " + o["description"] for o in options], [0, 1], False)
        check(verify(seats[2]), "Seat no longer waiting")
        peers[2].answer(requests[2], [options[i]["label"] for i in selected])
        check(backends[2][2] == [["PNG", "JPG"]], "Multiple answers lost")
        wait_until(lambda: "received PNG+JPG" in screen(seats[2]), "Multi-answer receipt missing")
        print("PASS explicit fixture returned two labels in one structured answer")
        peers[0].follow_up()
        wait_until(lambda: "followed JPG" in screen(seats[0]), "Follow-up absent from original TUI")
        check("fixture-follow-up" not in screen(seats[1]) and backends[1][2] == [["PNG"]], "Wrong target")
        print("PASS follow-up confined to the first original TUI")


if __name__ == "__main__":
    with tempfile.TemporaryDirectory(dir="/tmp", prefix="pri-peer.") as folder:
        run(Path(folder).resolve())
