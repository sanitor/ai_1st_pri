"""macOS integration check for decision gates in a disposable local Orca profile."""
import json
import tempfile
from pathlib import Path

from sandbox_orca import check, isolated_orca


def experiment(root):
    with isolated_orca(root) as (call, open_terminal):
        owner, other = [open_terminal(name, "sleep 120")["handle"] for name in ("owner", "other")]
        # No --from, matching the identity of an independent desktop helper.
        call("orchestration", "send", "--to", other, "--subject", "Local fixture",
             "--body", "Test routing", failure="no_active_sender_terminal")
        print("PASS standalone orchestration message refused")

        def create(command, *args):
            return call("orchestration", command, *args, "--from", owner, "--full")

        run = create("run-create", "--objective", "Test decision routing")["run"]
        task = create("task-create", "--spec", "Pick a sample format")["task"]
        check(run["id"] == task["run_id"], "Wrong run")
        current = [t for t in call("terminal", "list")["terminals"] if t["handle"] == owner]
        check(len(current) == 1 and task["created_by_terminal_handle"] == owner, "Ambiguous owner")
        t = current[0]
        check(task["created_by_pane_key"] == t["tabId"] + ":" + t["leafId"] and
              task["created_by_process_incarnation"] == t["ptyId"] + ":" + t["incarnationId"],
              "Task creator identity changed")

        def gate():
            return create("gate-create", "--task", task["id"], "--question", "Format?",
                          "--options", '["PNG","JPG"]')["gate"]["id"]

        def pending():
            return call("orchestration", "gate-list", "--run", run["id"], "--status",
                        "pending", "--full")["gates"]

        first = gate()
        gates = pending()
        check(len(gates) == 1 and gates[0]["id"] == first and gates[0]["task_id"] == task["id"]
              and gates[0]["run_id"] == run["id"] and json.loads(gates[0]["options"]) == ["PNG", "JPG"],
              "Gate schema changed")
        check(not any(w["agents"] for w in call("worktree", "ps")["worktrees"]),
              "A gate produced an agent seat")
        print("PASS gate discovery from a named run, no agent required")
        resolve = ("orchestration", "gate-resolve", "--id", first, "--resolution", "PNG", "--full")
        call(*resolve, failure="no_active_sender_terminal")
        call(*resolve, "--from", other, failure="run_required")
        check([g["id"] for g in pending()] == [first], "Unexpected gate mutation")
        print("PASS standalone and unrelated terminal rejected")
        receipt = call(*resolve, "--from", owner)["gate"]
        check(receipt["id"] == first and receipt["status"] == "resolved"
              and receipt["resolution"] == "PNG" and not pending(), "Invalid receipt")
        call("orchestration", "gate-resolve", "--id", first, "--resolution", "JPG",
             "--from", owner, failure="answer_conflict")
        print("PASS owner receipt and conflicting second answer")
        second = gate()
        check(second != first, "Gate ID reused")
        outside = create("gate-resolve", "--id", second, "--resolution", "other")["gate"]
        check(outside["resolution"] == "other", "Recheck option validation in this release")
        print("OBSERVED resolution accepts text outside the listed options")


if __name__ == "__main__":
    with tempfile.TemporaryDirectory(prefix="pri8.", dir="/tmp") as folder:
        experiment(Path(folder).resolve())
