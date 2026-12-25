"""Scripted loopback provider for disposable Claude Code and OpenCode terminals."""
from contextlib import contextmanager
from format_question import format_question
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
import json
import os
import shlex
import shutil
import threading


class Provider(BaseHTTPRequestHandler):
    def log_message(self, *args):
        pass

    def do_POST(self):
        data = json.loads(self.rfile.read(int(self.headers["Content-Length"])))
        if "count_tokens" in self.path:
            self.send_response(200)
            self.send_header("Content-Type", "application/json")
            self.end_headers()
            self.wfile.write(b'{"input_tokens":100}')
            return
        claude = "messages" in self.path
        name = "AskUserQuestion" if claude else "question"
        if self.server.mcp:
            name = "mcp__pri__ask_student" if claude else "pri_ask_student"
        if self.server.permission:
            name = "Write" if claude else "write"
        messages = data["messages"]
        names = [x.get("function", x)["name"] for x in data.get("tools", [])]
        results = [m for m in messages if m["role"] == "tool" or
                   (m["role"] == "user" and "tool_result" in str(m))]
        ask = name in names and "pri-fixture" in str(messages[-1]) and not results
        text = "fixture"
        if results and name in names:
            value = str(results[-1])
            answer = "+".join(x for x in ("PNG", "JPG", "WEBP") if x in value)
            follow = "fixture-follow-up" in str(messages[-1])
            text = ("followed " if follow else "received ") + answer
            self.server.answers.append(text)
        question = format_question(self.server.localized)
        question["multiSelect" if claude else "multiple"] = self.server.multi
        args = json.dumps(dict(questions=[question]))
        if self.server.mcp:
            args = json.dumps(dict(question="Choose formats", options=["PNG", "JPG"], multiple=True))
        if self.server.permission:
            args = json.dumps({"file_path" if claude else "filePath": str(self.server.permission),
                               "content": "fixture"})
        self.send_response(200)
        self.send_header("Content-Type", "text/event-stream")
        self.end_headers()

        def send(**payload):
            event = "event: " + payload["type"] + "\n" if claude else ""
            self.wfile.write((event + "data: " + json.dumps(payload) + "\n\n").encode())

        if claude:
            usage = dict(input_tokens=100, output_tokens=1)
            send(type="message_start", message=dict(id="msg_fixture", type="message",
                 role="assistant", model=data["model"], content=[], usage=usage, stop_reason=None))
            block = dict(type="tool_use", id="toolu_format", name=name, input={}) if ask else dict(type="text", text="")
            send(type="content_block_start", index=0, content_block=block)
            delta = dict(type="input_json_delta", partial_json=args) if ask else dict(type="text_delta", text=text)
            send(type="content_block_delta", index=0, delta=delta)
            send(type="content_block_stop", index=0)
            send(type="message_delta", delta=dict(stop_reason="tool_use" if ask else "end_turn"), usage=usage)
            send(type="message_stop")
        else:
            def chunk(delta, reason=None):
                send(id="chatcmpl-fixture", object="chat.completion.chunk", model=data["model"],
                     created=1, choices=[dict(index=0, delta=delta, finish_reason=reason)])
            chunk(dict(role="assistant"))
            if ask:
                chunk(dict(tool_calls=[dict(index=0, id="call_fixture", type="function",
                           function=dict(name=name, arguments=args))]))
            else:
                chunk(dict(content=text))
            chunk({}, "tool_calls" if ask else "stop")
            self.wfile.write(b"data: [DONE]\n\n")


@contextmanager
def provider(root, client, multi=False, permission=False, localized=False, hook_env=None, mcp=None):
    root.mkdir(mode=0o700)
    server = ThreadingHTTPServer(("127.0.0.1", 0), Provider)
    server.mcp = mcp
    server.localized = localized
    server.answers = []
    server.multi = multi
    server.permission = root.parent / "sample" / (client + "-fixture.txt") if permission else None
    threading.Thread(target=server.serve_forever, daemon=True).start()
    url = f"http://127.0.0.1:{server.server_port}"
    env = dict(HOME=root, TMPDIR=root, XDG_CONFIG_HOME=root / "config", XDG_CACHE_HOME=root / "cache",
               XDG_DATA_HOME=root / "data", XDG_STATE_HOME=root / "state", PATH=os.environ["PATH"],
               SHELL="/bin/sh", USER="fixture", TERM="xterm-256color", LANG="en_US.UTF-8")
    try:
        if client == "claude":
            env.update(CLAUDE_CONFIG_DIR=root, ANTHROPIC_BASE_URL=url, ANTHROPIC_AUTH_TOKEN="local-only",
                       CLAUDE_CODE_DISABLE_NONESSENTIAL_TRAFFIC="1", DISABLE_AUTOUPDATER="1")
            (root / ".claude.json").write_text(json.dumps(dict(hasCompletedOnboarding=True, theme="dark",
                projects={str(root.parent / "sample"): dict(hasTrustDialogAccepted=True)})))
            args = ["--model", "claude-sonnet-4-6", "pri-fixture"]
            if mcp:
                cfg = root / "mcp.json"
                cfg.write_text(json.dumps({"mcpServers":{"pri":dict(command=mcp[0], args=mcp[1:],
                               env=dict(HOME=str(root.parent)))}}))
                args = ["--strict-mcp-config", "--mcp-config", str(cfg),
                        "--allowedTools", "mcp__pri__ask_student", *args[:-1]]
        else:
            config = root / "opencode.json"
            env.update(OPENCODE_CONFIG=config, OPENCODE_DISABLE_MODELS_FETCH="true",
                       OPENCODE_DISABLE_AUTOUPDATE="true", OPENCODE_DISABLE_DEFAULT_PLUGINS="true",
                       OPENCODE_DISABLE_LSP_DOWNLOAD="true", OPENCODE_DISABLE_SHARE="true",
                       npm_config_registry=url, BUN_CONFIG_REGISTRY=url)
            mock = dict(npm="@ai-sdk/openai-compatible", name="fixture",
                        options=dict(baseURL=url + "/v1", apiKey="local-only"),
                        models=dict(mock=dict(name="mock", tool_call=True, limit=dict(context=128000, output=4096))))
            config.write_text(json.dumps(dict(provider=dict(pri=mock), model="pri/mock",
                small_model="pri/mock", enabled_providers=["pri"], permission=dict(edit="ask"), autoupdate=False)))
            if mcp:
                cfg = json.loads(config.read_text())
                cfg["mcp"] = {"pri": dict(type="local", command=mcp, timeout=130000, environment=dict(HOME=str(root.parent)))}
                config.write_text(json.dumps(cfg))
            args = ["--model", "pri/mock", "--prompt", "pri-fixture"]
        command = shlex.join(["env", "-i", *(f"{k}={v}" for k, v in env.items()), shutil.which(client), *args])
        if hook_env is not None:
            # Let Orca install its own hooks under the isolated HOME. XDG overrides
            # here would hide the generated OpenCode status plugin from its CLI.
            for k, v in env.items():
                if k.startswith(("CLAUDE_", "ANTHROPIC_", "OPENCODE_", "DISABLE_", "npm_", "BUN_")):
                    hook_env[k] = str(v)
            command = shlex.join([client, *args]) + "; exit"
            if mcp and client == "claude":
                command = "ENABLE_TOOL_SEARCH=false " + command
        yield command, server.answers
    finally:
        server.shutdown()
        server.server_close()
