import 'dart:convert';

enum SessionSource {
  orca('Orca'),
  thinkRail('ThinkRail'),
  t3code('T3 Code');

  const SessionSource(this.label);
  final String label;
}

class SourceUnavailable implements Exception {
  const SourceUnavailable();
}

abstract interface class SessionAdapter {
  SessionSource get source;
  void close();
  Future<SessionList> loadSnapshot();
  Future<void> focusSession(SessionSnapshot session);
}

enum AgentState { working, blocked, waiting, done, idle }

class AgentSnapshot {
  const AgentSnapshot({
    required this.paneKey,
    this.parentPaneKey,
    required this.state,
    required this.agentType,
    this.prompt = '',
    this.taskTitle,
    this.displayName,
    this.lastAssistantMessage,
    this.toolName,
    this.toolInput,
    this.interrupted = false,
    this.stateStartedAt = 0,
    this.updatedAt = 0,
  });

  final String paneKey;
  final String? parentPaneKey;
  final AgentState state;
  final String? agentType;
  final String prompt;
  final String? taskTitle;
  final String? displayName;
  final String? lastAssistantMessage;
  final String? toolName;
  final String? toolInput;
  final bool interrupted;
  final int stateStartedAt;
  final int updatedAt;
}

class WorkspaceSnapshot {
  const WorkspaceSnapshot({
    required this.worktreeId,
    required this.displayName,
    required this.status,
    this.repo,
    this.repoId,
    required this.unread,
    required this.agents,
  });

  final String worktreeId;
  final String displayName;
  final String status;
  final String? repo;
  final String? repoId;

  String get projectId => repoId != null
      ? 'id:$repoId'
      : repo != null
      ? 'repo:$repo'
      : 'worktree:$worktreeId';
  String? get projectName =>
      repo?.split(RegExp(r'[/\\]')).where((s) => s.isNotEmpty).lastOrNull;
  final bool unread;
  final List<AgentSnapshot> agents;
}

class SessionSnapshot {
  const SessionSnapshot({
    required this.worktree,
    required this.agent,
    this.terminalHandle,
    this.link,
    this.instance = 'local',
    this.completionUnread,
    this.source = SessionSource.orca,
  });

  final WorkspaceSnapshot worktree;
  final AgentSnapshot agent;
  final String? terminalHandle;
  final SessionSource source;
  final String instance;
  final Uri? link;
  final bool? completionUnread;
  bool? get unread =>
      source == SessionSource.orca ? worktree.unread : completionUnread;
  bool get connected => source != SessionSource.orca || terminalHandle != null;
  bool get canFocus => connected && (terminalHandle != null || link != null);
  String get projectId => source == SessionSource.orca
      ? worktree.projectId
      : jsonEncode([source.name, instance, worktree.projectId]);

  String get id => source == SessionSource.orca
      ? '${worktree.worktreeId}:${agent.paneKey}'
      : jsonEncode([projectId, worktree.worktreeId, agent.paneKey]);
}

class SessionList {
  const SessionList({required this.sessions});

  final List<SessionSnapshot> sessions;
}
