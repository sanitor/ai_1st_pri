import 'dart:convert';

import 'package:ai_1st_school_overlay/orca_adapter.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('joins agent pane keys to runtime-scoped terminal handles', () async {
    final runner = _FakeRunner({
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
    expect(snapshot.sessions.single.agent.state, OrcaAgentState.waiting);
  });

  test('refreshes a stale terminal handle once before focusing', () async {
    final runner = _StaleHandleRunner();
    final adapter = OrcaAdapter(runner: runner);
    final session = OrcaSessionSnapshot(
      worktree: const OrcaWorktreeSnapshot(
        worktreeId: 'repo::/tmp/worktree',
        displayName: 'Validation',
        status: 'working',
        unread: false,
        agents: [],
      ),
      agent: const OrcaAgentSnapshot(
        paneKey: 'tab-a:leaf-a',
        parentPaneKey: null,
        state: OrcaAgentState.working,
        agentType: 'codex',
        prompt: '',
        taskTitle: null,
        displayName: null,
        lastAssistantMessage: null,
        toolName: null,
        toolInput: null,
        interrupted: false,
        stateStartedAt: 10,
        updatedAt: 20,
      ),
      terminalHandle: 'term-stale',
    );

    await adapter.focusSession(session);

    expect(runner.focusedHandles, ['term-stale', 'term-fresh']);
  });
}

String _json(Map<String, Object?> result) => jsonEncode({'ok': true, 'result': result});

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
  final List<String> focusedHandles = [];

  @override
  Future<OrcaCommandResult> run(List<String> arguments) async {
    if (arguments.take(2).join(' ') == 'terminal switch') {
      final handle = arguments[arguments.indexOf('--terminal') + 1];
      focusedHandles.add(handle);
      if (handle == 'term-stale') {
        return const OrcaCommandResult(exitCode: 1, stdout: '', stderr: 'stale');
      }
      return const OrcaCommandResult(exitCode: 0, stdout: '{}', stderr: '');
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
      return OrcaCommandResult(
        exitCode: 0,
        stdout: _json({
          'terminals': [
            {
              'handle': 'term-fresh',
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
