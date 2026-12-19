import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'cli_commands.dart';
import 'linked_adapter.dart';
import 'session.dart';

class T3CodeAdapter extends LinkedAdapter {
  T3CodeAdapter(
    this.folders, {
    this.executable,
    this.port = 3773,
    OpenLink openLink = openDesktopLink,
  }) : super(openLink);
  final List<String> folders;
  final String? executable;
  final int port;
  HttpClient? _discovery;
  final _commands = CliCommands();
  @override
  SessionSource get source => SessionSource.t3code;
  @override
  void close() {
    super.close();
    _commands.cancel();
    _discovery?.close(force: true);
  }

  // A local browser session and app.t3.codes have separate pairing state.
  // Only substitute a loopback origin when the same environment is serving it.
  @override
  Future<Uri> resolveLink(Uri uri) async {
    if (uri.scheme != 'https') return uri;
    final client = HttpClient()..findProxy = (_) => 'DIRECT';
    _discovery = client;
    final origin = Uri.http('127.0.0.1:$port', '/.well-known/t3/environment');
    Future<Uri> resolve() async {
      final request = await client.getUrl(origin);
      request.followRedirects = false;
      final response = await request.close();
      if (response.statusCode != 200) return uri;
      final bytes = BytesBuilder();
      await for (final chunk in response) {
        if (bytes.length + chunk.length > 65536) return uri;
        bytes.add(chunk);
      }
      final data = jsonDecode(utf8.decode(bytes.takeBytes()));
      if (data is! Map || data['environmentId'] != uri.pathSegments[1]) {
        return uri;
      }
      return uri.replace(scheme: 'http', host: origin.host, port: port);
    }

    try {
      return await resolve().timeout(const Duration(seconds: 1));
    } on Exception {
      return uri;
    } finally {
      client.close(force: true);
      _discovery = null;
    }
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

  Future<List> _list(String binary, String path) async {
    if (closed) throw const SourceUnavailable();
    final result = await _commands.run(binary, [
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
    if (closed) throw const SourceUnavailable();
    final binary = _binary;
    final result = await _commands.run(binary, const [
      '--version',
    ], const Duration(seconds: 8));
    if (result.exitCode != 0) throw const VersionFailure();
    final warning = source.checkVersion(
      result.stdout.trim().replaceFirst(RegExp(r'^t3\s+'), ''),
    );
    final seats = <String, SessionSnapshot>{};
    for (final folder in folders.toSet()) {
      final rows = await _list(binary, folder);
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
    return SessionList(
      sessions: seats.values.toList(),
      versionWarning: warning,
    );
  }
}
