import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'linked_adapter.dart';
import 'session.dart';

/// ThinkRail's local browser host. Only request sidebar metadata.
class ThinkRailAdapter extends LinkedAdapter {
  ThinkRailAdapter({this.port = 24242, OpenLink openLink = openDesktopLink})
    : super(openLink);
  final int port;
  @override
  SessionSource get source => SessionSource.thinkRail;
  final _clients = <HttpClient>{};
  final _sockets = <WebSocket>{};

  @override
  void close() {
    super.close();
    for (final socket in _sockets) {
      unawaited(socket.close());
    }
    for (final client in _clients) {
      client.close(force: true);
    }
  }

  @override
  Future<SessionList> loadSnapshot() async {
    if (closed) throw const SourceUnavailable();
    final client = HttpClient()..findProxy = (_) => 'DIRECT';
    _clients.add(client);
    WebSocket? active;
    StreamIterator<dynamic>? incoming;
    var expired = false;
    Future<SessionList> fetch() async {
      final ws = await WebSocket.connect(
        'ws://localhost:$port/ws?protocol=147',
        customClient: client,
      );
      if (closed || expired) {
        await ws.close();
        throw const SourceUnavailable();
      }
      active = ws;
      _sockets.add(ws);
      final frames = StreamIterator(ws);
      incoming = frames;
      Future<Map> receive(String key, String value) async {
        while (await frames.moveNext()) {
          final frame = frames.current;
          if (frame is! String) continue;
          final message = jsonDecode(frame) as Map;
          if (message[key] == value) return message;
        }
        throw const SourceUnavailable();
      }

      final welcome = await receive('channel', 'server.welcome');
      final warning = source.checkVersion(welcome['data']['appVersion']);
      final projects = <String, String>{
        for (final p in welcome['data']['projects'] as List)
          if (p['closed'] != true) requiredId(p['id']): requiredId(p['name']),
      };
      var seq = 0;
      Future<List> request(String method, Map<String, Object> params) async {
        final id = 'classroom-${++seq}';
        ws.add(jsonEncode({'id': id, 'method': method, 'params': params}));
        final reply = await receive('id', id);
        if (reply['ok'] != true) {
          throw const FormatException('Unsupported ThinkRail method');
        }
        return reply['result'] as List;
      }

      final rows = await request('session.stateList', {});
      final workspaces = <(String, String), String>{};
      final ids = rows
          .map((row) => requiredId(row['projectId']))
          .where(projects.containsKey)
          .toSet();
      for (final id in ids) {
        final list = await request('workspace.list', {
          'projectId': id,
          'includeDiffStats': false,
        });
        for (final w in list) {
          if (w['projectId'] == id && w['deletionPending'] != true) {
            workspaces[(id, requiredId(w['id']))] = requiredId(w['name']);
          }
        }
      }
      final seats = <SessionSnapshot>[];
      for (final row in rows) {
        final project = requiredId(row['projectId']),
            workspace = requiredId(row['workspaceId']),
            id = requiredId(row['sessionId']);
        final name = workspaces[(project, workspace)];
        if (name == null) continue;
        final state = row['state'] as Map;
        final outcome = state['completion']?['outcome'];
        final working =
            state['execution'] == 'running' || state['backgroundWork'] == true;
        final activity = state['needsInput'] != null
            ? AgentState.waiting
            : working
            ? AgentState.working
            : outcome == null
            ? AgentState.idle
            : AgentState.done;
        final agent = AgentSnapshot(
          paneKey: id,
          agentType: 'ThinkRail',
          state: activity,
          interrupted:
              activity == AgentState.done &&
              ['failed', 'interrupted', 'cancelled'].contains(outcome),
          taskTitle: row['title'] as String?,
          prompt: row['firstPrompt'] as String? ?? '',
        );
        final route = [
          'projects',
          project,
          'workspaces',
          workspace,
          'chats',
          id,
        ].map(Uri.encodeComponent).join('/');
        seats.add(
          SessionSnapshot(
            source: source,
            instance: 'localhost:$port',
            agent: agent,
            worktree: WorkspaceSnapshot(
              worktreeId: workspace,
              displayName: name,
              repoId: project,
              repo: projects[project],
              status: activity.name,
              unread: false,
              agents: [agent],
            ),
            completionUnread: state['completionUnread'] as bool?,
            link: Uri.parse('http://localhost:$port/#/v1/$route'),
          ),
        );
      }
      return SessionList(sessions: seats, versionWarning: warning);
    }

    try {
      return await fetch().timeout(const Duration(seconds: 5));
    } finally {
      expired = true;
      // StreamIterator pauses after each reply. Release it so the peer can close.
      unawaited(incoming?.cancel());
      _sockets.remove(active);
      if (active != null) unawaited(active!.close());
      _clients.remove(client);
      client.close(force: true);
    }
  }
}
