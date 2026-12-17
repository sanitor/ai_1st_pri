import 'dart:async';
import 'dart:io';
import 'dart:convert';

import 'package:ai_1st_school_overlay/orca_adapter.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('major mismatch blocks Orca before listing worktrees', () async {
    final runner = _FakeRunner({
      'status --json': _json({
        'runtime': {'appVersion': '2.4.232'},
      }),
    });
    await expectLater(
      OrcaAdapter(runner: runner).loadSnapshot(),
      throwsA(isA<VersionFailure>()),
    );
  });
  test('Finder launch resolves bundled Orca without Homebrew PATH', () {
    const bin = '/Applications/Orca.app/Contents/Resources/bin/orca';
    expect(
      ProcessOrcaCommandRunner.resolveMacExecutable(
        home: '/tmp/home',
        exists: (path) => path == bin,
      ),
      bin,
    );
    expect(
      ProcessOrcaCommandRunner.resolveMacExecutable(
        home: null,
        exists: (_) => false,
      ),
      'orca',
    );
  });
  test('missing executable is distinct from a stopped runtime', () async {
    final adapter = OrcaAdapter(
      runner: ProcessOrcaCommandRunner(executable: '/missing-ai1/orca'),
    );
    await expectLater(adapter.loadSnapshot(), throwsA(isA<OrcaCliMissing>()));
  });
  test('a stalled command is terminated', () async {
    final runner = ProcessOrcaCommandRunner(
      executable: Platform.isWindows ? 'ping.exe' : '/bin/sleep',
      timeout: const Duration(milliseconds: 100),
    );
    await expectLater(
      runner.run(Platform.isWindows ? ['-n', '15', '127.0.0.1'] : ['15']),
      throwsA(isA<TimeoutException>()),
    );
  });
  test('unknown Orca states report incompatible data', () {
    expect(
      () => parseOrcaAgent({'paneKey': 'tab:a', 'state': 'future-state'}),
      throwsFormatException,
    );
  });

  test('joins agent pane keys to runtime-scoped terminal handles', () async {
    final runner = _FakeRunner({
      'status --json': _json({
        'runtime': {'appVersion': '1.4.232'},
      }),
      'worktree ps --json': _json({
        'worktrees': [
          {
            'worktreeId': 'repo::/tmp/worktree',
            'displayName': 'Orca validation',
            'status': 'permission',
            'unread': true,
            'agents': [
              {
                'paneKey': 'tab-a:leaf-a',
                'parentPaneKey': null,
                'state': 'waiting',
                'agentType': 'omp',
                'prompt': 'verify overlay',
                'taskTitle': 'Validation',
                'displayName': 'OMP worker',
                'lastAssistantMessage': null,
                'toolName': null,
                'toolInput': null,
                'interrupted': false,
                'stateStartedAt': 10,
                'updatedAt': 20,
              },
            ],
          },
        ],
      }),
      'terminal list --json': _json({
        'terminals': [
          {
            'handle': 'term-live',
            'worktreeId': 'repo::/tmp/worktree',
            'tabId': 'tab-a',
            'leafId': 'leaf-a',
            'connected': true,
          },
        ],
      }),
    });

    final snapshot = await OrcaAdapter(runner: runner).loadSnapshot();

    expect(snapshot.sessions, hasLength(1));
    expect(snapshot.sessions.single.terminalHandle, 'term-live');
    expect(snapshot.sessions.single.agent.state, AgentState.waiting);
  });

  test('refreshes a stale terminal handle once before focusing', () async {
    final runner = _StaleHandleRunner();
    final adapter = OrcaAdapter(runner: runner);
    final session = (await adapter.loadSnapshot()).sessions.single;
    await adapter.focusSession(session);

    expect(runner.focusedHandles, ['term-stale', 'term-fresh']);
    expect(runner.reads, 3);
  });

  test('Orca 1.4.232 nested focus receipt succeeds without retry', () async {
    final runner = _StaleHandleRunner()
      ..receipt = _json({
        'focus': {
          'navigated': true,
          'handle': 'term-stale',
          'worktreeId': 'repo::/tmp/worktree',
        },
      });
    final adapter = OrcaAdapter(runner: runner);
    await adapter.focusSession((await adapter.loadSnapshot()).sessions.single);
    expect(runner.focusedHandles, ['term-stale']);
  });

  for (final receipt in [
    _json({
      'focus': {'navigated': true, 'handle': 'other'},
    }),
    _json({
      'focus': {'navigated': true, 'worktreeId': 'other'},
    }),
    _json({
      'focus': {'navigated': false},
      'navigated': true,
    }),
    '{}',
    'bad json',
    _json({'navigated': false}),
    '{"ok":false,"result":{"navigated":true}}',
  ]) {
    test('rejects ambiguous switch receipt $receipt after one retry', () async {
      final runner = _StaleHandleRunner()..receipt = receipt;
      final adapter = OrcaAdapter(runner: runner);
      final session = (await adapter.loadSnapshot()).sessions.single;
      await expectLater(
        adapter.focusSession(session),
        throwsA(isA<OrcaAdapterException>()),
      );
      expect(runner.focusedHandles, hasLength(2));
    });
  }

  test('duplicate live handles prevent any switch', () async {
    final runner = _StaleHandleRunner();
    final adapter = OrcaAdapter(runner: runner);
    final session = (await adapter.loadSnapshot()).sessions.single;
    runner.duplicate = true;
    await expectLater(
      adapter.focusSession(session),
      throwsA(isA<OrcaAdapterException>()),
    );
    expect(runner.focusedHandles, isEmpty);
  });
}

String _json(Map<String, Object?> result) =>
    jsonEncode({'ok': true, 'result': result});

class _FakeRunner implements OrcaCommandRunner {
  _FakeRunner(this.outputs);

  final Map<String, String> outputs;

  @override
  Future<OrcaCommandResult> run(List<String> arguments) async {
    final key = arguments.join(' ');
    return OrcaCommandResult(exitCode: 0, stdout: outputs[key]!, stderr: '');
  }
}

class _StaleHandleRunner implements OrcaCommandRunner {
  int reads = 0;
  bool duplicate = false;
  String? receipt;
  final List<String> focusedHandles = [];

  @override
  Future<OrcaCommandResult> run(List<String> arguments) async {
    if (arguments.first == 'status') {
      return OrcaCommandResult(
        exitCode: 0,
        stdout: _json({
          'runtime': {'appVersion': '1.4.232'},
        }),
        stderr: '',
      );
    }
    if (arguments.take(2).join(' ') == 'terminal switch') {
      final handle = arguments[arguments.indexOf('--terminal') + 1];
      focusedHandles.add(handle);
      if (receipt == null && handle == 'term-stale') {
        return const OrcaCommandResult(
          exitCode: 1,
          stdout: '',
          stderr: 'stale',
        );
      }
      return OrcaCommandResult(
        exitCode: 0,
        stdout: receipt ?? _json({'navigated': true}),
        stderr: '',
      );
    }
    if (arguments.join(' ') == 'worktree ps --json') {
      return OrcaCommandResult(
        exitCode: 0,
        stdout: _json({
          'worktrees': [
            {
              'worktreeId': 'repo::/tmp/worktree',
              'displayName': 'Validation',
              'status': 'working',
              'unread': false,
              'agents': [
                {
                  'paneKey': 'tab-a:leaf-a',
                  'parentPaneKey': null,
                  'state': 'working',
                  'agentType': 'codex',
                  'prompt': '',
                  'taskTitle': null,
                  'displayName': null,
                  'lastAssistantMessage': null,
                  'toolName': null,
                  'toolInput': null,
                  'interrupted': false,
                  'stateStartedAt': 10,
                  'updatedAt': 20,
                },
              ],
            },
          ],
        }),
        stderr: '',
      );
    }
    if (arguments.join(' ') == 'terminal list --json') {
      reads++;
      return OrcaCommandResult(
        exitCode: 0,
        stdout: _json({
          'terminals': [
            for (var n = 0; n < (duplicate ? 2 : 1); n++)
              {
                'handle': reads == 1
                    ? 'term-cached'
                    : reads == 2
                    ? 'term-stale'
                    : 'term-fresh',
                'worktreeId': 'repo::/tmp/worktree',
                'tabId': 'tab-a',
                'leafId': 'leaf-a',
                'connected': true,
              },
          ],
        }),
        stderr: '',
      );
    }
    throw StateError('Unexpected command: ${arguments.join(' ')}');
  }
}
