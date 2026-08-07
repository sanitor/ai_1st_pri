import { appendFileSync, mkdirSync } from "node:fs";
import { dirname } from "node:path";
import type { ExtensionAPI } from "@oh-my-pi/pi-coding-agent";

type State = "idle" | "working" | "waiting_user" | "completed" | "failed" | "stopped";

export default function ai1stStatusExtension(pi: ExtensionAPI) {
  const statusFile = process.env.AI1ST_STATUS_FILE;

  function emit(state: State, event: string, summary?: string) {
    if (!statusFile) return;
    try {
      mkdirSync(dirname(statusFile), { recursive: true });
      appendFileSync(
        statusFile,
        `${JSON.stringify({
          state,
          event,
          summary,
          timestamp: Date.now(),
          pid: process.pid,
        })}\n`,
        "utf8",
      );
    } catch (error) {
      pi.logger.error("Failed to emit AI 1st Pri. status", { error, statusFile });
    }
  }

  pi.on("session_start", async () => emit("idle", "session_start"));
  pi.on("input", async () => emit("working", "input"));
  pi.on("agent_start", async () => emit("working", "agent_start"));
  pi.on("turn_start", async () => emit("working", "turn_start"));
  pi.on("tool_call", async event => emit("working", "tool_call", event.toolName));
  pi.on("tool_result", async event => emit("working", "tool_result", event.toolName));
  pi.on("tool_approval_requested", async () => emit("waiting_user", "tool_approval_requested"));
  pi.on("tool_approval_resolved", async () => emit("working", "tool_approval_resolved"));
  pi.on("agent_end", async event => {
    if (event.willContinue) {
      emit("working", "agent_end_continuing");
      return;
    }

    let failed = false;
    let summary: string | undefined;
    for (let index = event.messages.length - 1; index >= 0; index--) {
      const message = event.messages[index];
      if (message.role !== "assistant") continue;
      failed = message.stopReason === "error";
      summary = failed ? message.errorMessage : undefined;
      break;
    }
    emit(failed ? "failed" : "completed", "agent_end", summary);
  });
  pi.on("session_shutdown", async () => emit("stopped", "session_shutdown"));

  pi.registerCommand("ai1st-permission-probe", {
    description: "Exercise the AI 1st Pri. waiting-user status sidechannel",
    handler: async (_args, ctx) => {
      emit("waiting_user", "permission_probe_requested");
      const approved = await ctx.ui.confirm(
        "AI 一小状态验证",
        "允许这次无副作用的权限状态探针吗？",
      );
      emit("idle", "permission_probe_resolved", approved ? "approved" : "rejected");
      ctx.ui.notify(approved ? "Permission probe approved" : "Permission probe rejected", "info");
    },
  });
}
