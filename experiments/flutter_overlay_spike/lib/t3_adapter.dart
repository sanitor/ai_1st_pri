import 'cli_commands.dart';
import 'dart:convert';
import 'dart:io';
import 'linked_adapter.dart';
import 'session.dart';

class T3CodeAdapter extends LinkedAdapter {
  T3CodeAdapter(
    this.folders, {
    this.executable,
    OpenLink openLink = openMacLink,
  }) : super(openLink);
  final List<String> folders;
  final String? executable;
  final _commands = CliCommands();
  @override
  SessionSource get source => SessionSource.t3code;
  @override
  void close() {
    super.close();
    _commands.cancel();
  }

  String get _binary {
    final home = Platform.environment['HOME'];
    return executable ??
        [
          if (home != null) '$home/.local/bin/t3',
          if (home != null) '$home/.t3/bin/t3',
          '/opt/homebrew/bin/t3',
          '/usr/local/bin/t3',
        ].where((path) => File(path).existsSync()).firstOrNull ??
        't3';
  }

  Future<List> _list(String path) async {
    if (closed) throw const SourceUnavailable();
    final result = await _commands.run(_binary, [
      'thread',
      'list',
      '--project',
      path,
      '--json',
    ], const Duration(seconds: 8));
    if (result.exitCode != 0) throw const SourceUnavailable();
    return jsonDecode(result.stdout) as List;
  }

  // Accept only a link to this exact thread. Do not launch arbitrary CLI output.
  static Uri? threadLink(Object? raw, String thread) {
    if (raw is! String) return null;
    final url = Uri.tryParse(raw);
    if (url == null ||
        url.hasQuery ||
        url.hasFragment ||
        url.userInfo.isNotEmpty ||
        url.hasPort) {
      return null;
    }
    final parts = url.pathSegments;
    final hosted =
        url.scheme == 'https' &&
        url.host == 'app.t3.codes' &&
        parts.length == 3 &&
        parts.first == 'threads';
    final custom =
        url.scheme == 't3-thread' && url.host == 'v2' && parts.length == 2;
    if (!hosted && !custom) return null;
    final env = parts[parts.length - 2];
    if (parts.last != thread ||
        [env, thread].any(
          (s) =>
              s.isEmpty ||
              s == '.' ||
              s == '..' ||
              s.contains('/') ||
              s.contains('\\'),
        )) {
      return null;
    }
    return url;
  }

  @override
  Future<SessionList> loadSnapshot() async {
    final seats = <String, SessionSnapshot>{};
    for (final folder in folders.toSet()) {
      final rows = await _list(folder);
      for (final row in rows) {
        if (row['relationshipToParent'] == 'subagent' ||
            row['settled'] == true) {
          continue;
        }
        final project = requiredId(row['projectId']),
            id = requiredId(row['threadId']);
        final status = requiredId(row['status']);
        final state = row['waitingForInput'] == true
            ? AgentState.waiting
            : switch (status) {
                'preparing' ||
                'queued' ||
                'starting' ||
                'running' ||
                'waiting' => AgentState.working,
                'completed' ||
                'interrupted' ||
                'failed' ||
                'cancelled' ||
                'rolled_back' => AgentState.done,
                'idle' => AgentState.idle,
                _ => throw const FormatException('Unsupported T3 Code state'),
              };
        final agent = AgentSnapshot(
          paneKey: id,
          agentType: row['providerInstanceId'] as String? ?? 'T3 Code',
          state: state,
          taskTitle: row['title'] as String?,
          interrupted: state == AgentState.done && status != 'completed',
        );
        final seat = SessionSnapshot(
          source: source,
          agent: agent,
          link: threadLink(row['link'], id),
          worktree: WorkspaceSnapshot(
            worktreeId: project,
            repoId: project,
            repo: folder,
            displayName: 'T3 Code · ${id.substring(0, id.length.clamp(0, 8))}',
            status: status,
            unread: false,
            agents: [agent],
          ),
        );
        seats.putIfAbsent(seat.id, () => seat);
      }
    }
    return SessionList(sessions: seats.values.toList());
  }
}
