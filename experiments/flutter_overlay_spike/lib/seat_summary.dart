import 'l10n/strings.dart';
import 'package:flutter/widgets.dart';
import 'session.dart';

// Keep excerpts local. Do not fall back to tool arguments or terminal text.
String _plain(String? text) => (text ?? '')
    .replaceAll(RegExp(r'```[\s\S]*?(?:```|$)'), ' ')
    .replaceAllMapped(RegExp(r'\[([^\]]+)\]\([^)]+\)'), (m) => m[1]!)
    .replaceAll(
      RegExp(r'^\s*(?:#{1,6}|[-*>•]+|\d+[.)])\s+', multiLine: true),
      '',
    )
    .replaceAll(RegExp(r'[*`]+'), '')
    .replaceAll(RegExp(r'\s+'), ' ')
    .trim();

String _short(String text, int limit) {
  final chars = text.characters;
  return chars.length <= limit ? text : '${chars.take(limit - 1)}…';
}

String seatSummary(AgentSnapshot agent, [Strings? strings]) {
  final l = strings ?? lookupStrings(const Locale('zh'));
  final task = [
    agent.taskTitle,
    agent.prompt,
    agent.displayName,
  ].map(_plain).where((s) => s.isNotEmpty).firstOrNull;
  final reply = _plain(agent.lastAssistantMessage);
  if (agent.interrupted ||
      agent.state == AgentState.waiting ||
      agent.state == AgentState.blocked) {
    return _short(reply.isNotEmpty ? reply : task ?? l.noTask, 110);
  }
  if (agent.state == AgentState.done) {
    if (reply.isEmpty) {
      return task == null ? l.noResult : l.resultTask(_short(task, 75));
    }
    // Include a verification or caveat even when it comes after a long change list.
    final parts = reply
        .split(RegExp(r'(?<=[。！？])|(?<=[.!?])\s+'))
        .map((s) => s.trim())
        .where((s) => s.isNotEmpty)
        .toList();
    final result =
        parts
            .skip(1)
            .where(
              (s) => RegExp(
                r'未完成|未验证|未通过|失败|受阻|尚未|failed|blocked|not tested',
                caseSensitive: false,
              ).hasMatch(s),
            )
            .firstOrNull ??
        parts
            .skip(1)
            .where(
              (s) => RegExp(
                r'测试|验证|通过|passed|verified',
                caseSensitive: false,
              ).hasMatch(s),
            )
            .firstOrNull;
    if (result != null) {
      return '${_short(parts.first, 52)} ${_short(result, 46)}';
    }
    return _short(reply, 100);
  }
  final tool = _short(_plain(agent.toolName), 20);
  final work = task ?? (reply.isEmpty ? l.noTask : reply);
  return '${tool.isEmpty ? "" : "$tool · "}${_short(work, 88)}';
}
