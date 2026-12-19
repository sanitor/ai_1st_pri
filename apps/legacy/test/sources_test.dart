import 'dart:convert';
import 'dart:io';
import 'package:ai_1st_school_overlay/thinkrail_adapter.dart';
import 'package:ai_1st_school_overlay/t3_adapter.dart';
import 'package:ai_1st_school_overlay/session.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('version policy checks major before minor and ignores patch', () {
    expect(SessionSource.orca.checkVersion('v1.4.1-beta.1+build'), isNull);
    expect(SessionSource.thinkRail.checkVersion('0.4.2'), '0.4.2');
    expect(SessionSource.t3code.checkVersion('0.10.0'), '0.10.0');
    for (final input in ['1.1.16', '1.2.0', null, 'broken']) {
      expect(
        () => SessionSource.t3code.checkVersion(input),
        throwsA(isA<VersionFailure>()),
      );
    }
  });
  test(
    'ThinkRail reads local metadata, rechecks before opening the chat',
    () async {
      final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
      addTearDown(() => server.close(force: true));
      final opened = <Uri>[];
      final adapter = ThinkRailAdapter(
        port: server.port,
        openLink: (url) async {
          opened.add(url);
        },
      );
      addTearDown(adapter.close);
      var reads = 0;
      server.listen((request) async {
        expect(request.uri.path, '/ws');
        final socket = await WebSocketTransformer.upgrade(request);
        socket.add(
          jsonEncode({
            'channel': 'server.welcome',
            'data': {
              'appVersion': '0.5.0',
              'projects': [
                {'id': 'p', 'name': 'Shared'},
              ],
            },
          }),
        );
        await for (final raw in socket) {
          final msg = jsonDecode(raw as String);
          final sessions = msg['method'] == 'session.stateList';
          if (sessions) {
            reads++;
          } else {
            expect(msg['method'], 'workspace.list');
            expect(msg['params']['projectId'], 'p');
          }
          socket.add(
            jsonEncode({
              'id': msg['id'],
              'ok': true,
              'result': sessions
                  ? [
                      for (final (i, state) in [
                        {
                          'execution': 'idle',
                          'completion': {'outcome': 'succeeded'},
                          'completionUnread': true,
                        },
                        {
                          'execution': 'running',
                          'needsInput': {'kind': 'dialog'},
                        },
                        {'execution': 'idle', 'backgroundWork': true},
                        {
                          'execution': 'idle',
                          'completion': {'outcome': 'failed'},
                        },
                      ].indexed)
                        {
                          'sessionId': 'chat $i',
                          'projectId': 'p',
                          'workspaceId': 'w',
                          'state': state,
                        },
                    ]
                  : [
                      {'projectId': 'p', 'id': 'w', 'name': 'main'},
                    ],
            }),
          );
        }
      });
      final seats = (await adapter.loadSnapshot()).sessions;
      expect(seats.map((e) => e.agent.state), [
        AgentState.done,
        AgentState.waiting,
        AgentState.working,
        AgentState.done,
      ]);
      expect(seats.first.unread, true);
      expect(seats.last.agent.interrupted, true);
      await adapter.focusSession(seats.first);
      expect(reads, 2);
      expect(
        opened.single.toString(),
        'http://localhost:${server.port}/#/v1/projects/p/workspaces/w/chats/chat%200',
      );
    },
  );
  test('ThinkRail on macOS may bind only IPv6 localhost', () async {
    final server = await HttpServer.bind(
      InternetAddress.loopbackIPv6,
      0,
      v6Only: true,
    );
    addTearDown(() => server.close(force: true));
    server.listen((request) async {
      final socket = await WebSocketTransformer.upgrade(request);
      socket.add(
        jsonEncode({
          'channel': 'server.welcome',
          'data': {'appVersion': '0.5.0', 'projects': []},
        }),
      );
      await for (final raw in socket) {
        socket.add(
          jsonEncode({
            'id': jsonDecode(raw as String)['id'],
            'ok': true,
            'result': [],
          }),
        );
      }
    });
    final adapter = ThinkRailAdapter(port: server.port);
    addTearDown(adapter.close);
    expect((await adapter.loadSnapshot()).sessions, isEmpty);
  });

  test(
    'T3 uses a paired local origin only for the matching environment',
    () async {
      final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
      addTearDown(() => server.close(force: true));
      var environment = 'other';
      server.listen((request) async {
        expect(request.uri.path, '/.well-known/t3/environment');
        request.response.write(jsonEncode({'environmentId': environment}));
        await request.response.close();
      });
      final adapter = T3CodeAdapter([], port: server.port);
      addTearDown(adapter.close);
      final link = Uri.parse('https://app.t3.codes/threads/env/mcp%3Aone');
      expect(await adapter.resolveLink(link), link);
      environment = 'env';
      expect(
        (await adapter.resolveLink(link)).toString(),
        'http://127.0.0.1:${server.port}/threads/env/mcp%3Aone',
      );
    },
  );

  test(
    'T3 uses exact project arguments and rejects unsafe or changed links',
    () async {
      final temp = await Directory.systemTemp.createTemp('classroom');
      addTearDown(() => temp.delete(recursive: true));
      final cli = File('${temp.path}/t3${Platform.isWindows ? '.cmd' : ''}');
      const link = 'https://app.t3.codes/threads/env/one';
      void fixture(String url) {
        const winPath = r'C:\Users\test\My Project';
        final rows =
            '[{"threadId":"one","projectId":"p","status":"completed","link":"$url"},{"threadId":"two","projectId":"p","status":"running","waitingForInput":true,"link":"file:///tmp/x"},{"threadId":"sub","projectId":"p","relationshipToParent":"subagent","status":"idle"}]';
        if (Platform.isWindows) {
          cli.writeAsStringSync('''@echo off
if "%~1"=="--version" (echo t3 v0.1.16 & exit /b 0)
if not "%~1 %~2 %~3 %~4 %~5"=="thread list --project $winPath --json" exit /b 1
echo $rows
''');
          return;
        }
        cli.writeAsStringSync('''#!/bin/sh
if [ "\$1" = "--version" ]; then echo "t3 v0.1.16"; exit 0; fi
[ "\$*" = "thread list --project /Users/test/My Project --json" ] || exit 1
echo '$rows'
''');
      }

      fixture(link);
      if (!Platform.isWindows) {
        await Process.run('chmod', ['+x', cli.path]);
      }
      final opened = <Uri>[];
      final adapter = T3CodeAdapter(
        [
          Platform.isWindows
              ? r'C:\Users\test\My Project'
              : '/Users/test/My Project',
        ],
        executable: cli.path,
        port: 0,
        openLink: (url) async {
          opened.add(url);
        },
      );
      addTearDown(adapter.close);
      final seats = (await adapter.loadSnapshot()).sessions;
      expect(seats.length, 2);
      expect(seats.first.worktree.projectName, 'My Project');
      expect(seats.first.unread, isNull);
      expect(seats.first.agent.state, AgentState.done);
      expect(seats.last.agent.state, AgentState.waiting);
      expect(seats.last.connected, true);
      expect(seats.last.canFocus, false);
      expect(T3CodeAdapter.threadLink(link, 'two'), isNull);
      expect(
        T3CodeAdapter.threadLink(
          'https://evil.t3.codes/threads/env/one',
          'one',
        ),
        isNull,
      );
      await adapter.focusSession(seats.first);
      fixture('t3-thread://v2/new/one');
      await expectLater(
        adapter.focusSession(seats.first),
        throwsA(isA<SourceUnavailable>()),
      );
      expect(opened.single.toString(), link);
    },
  );
}
