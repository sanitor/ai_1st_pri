import 'dart:async';
import 'dart:io';

import 'package:ai_1st_school_terminal/main.dart';
import 'package:ai_1st_school_terminal/omp_status.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pty2/pty2.dart';

Future<String> waitForFileContains(File file, String marker) async {
  final deadline = DateTime.now().add(const Duration(seconds: 15));
  while (DateTime.now().isBefore(deadline)) {
    if (file.existsSync()) {
      final content = file.readAsStringSync();
      if (content.contains(marker)) return content;
    }
    await Future<void>.delayed(const Duration(milliseconds: 100));
  }
  throw TimeoutException('Timed out waiting for $marker in ${file.path}');
}

Future<void> waitForSessionState(
  ManagedTerminalSession session,
  OmpSessionState expected,
) async {
  final deadline = DateTime.now().add(const Duration(seconds: 15));
  while (DateTime.now().isBefore(deadline)) {
    if (session.state.value == expected) return;
    await Future<void>.delayed(const Duration(milliseconds: 100));
  }
  throw TimeoutException('Timed out waiting for $expected');
}

void main() {
  test('PowerShell supports UTF-8 and ANSI through Windows ConPTY', () async {
    if (!Platform.isWindows) return;

    final pty = PseudoTerminal.start(
      r'C:\Windows\System32\WindowsPowerShell\v1.0\powershell.exe',
      const ['-NoLogo', '-NoProfile'],
      workingDirectory: Directory.current.path,
      environment: Map<String, String>.from(Platform.environment),
    );
    final output = StringBuffer();
    final markerSeen = Completer<void>();
    final subscription = pty.out.listen((chunk) {
      output.write(chunk);
      if (!markerSeen.isCompleted &&
          output.toString().contains('\u001b[32mAI1ST_CONPTY_READY')) {
        markerSeen.complete();
      }
    });
    addTearDown(() async {
      pty.kill();
      await subscription.cancel();
    });

    pty.resize(120, 40);
    pty.write(
      '[Console]::OutputEncoding = [System.Text.UTF8Encoding]::new(); '
      'Write-Host "\$([char]27)[32mAI1ST_CONPTY_READY 中文 '
      '\$([char]27)[0m"\r\n',
    );

    await markerSeen.future.timeout(const Duration(seconds: 15));
    expect(output.toString(), contains('AI1ST_CONPTY_READY'));
    expect(output.toString(), contains('\u001b[32m'));

    pty.write('exit\r\n');
    expect(await pty.exitCode.timeout(const Duration(seconds: 15)), 0);
  });

  test('Oh My Pi starts and exits inside Windows ConPTY', () async {
    if (!Platform.isWindows) return;
    final which = Process.runSync('where.exe', ['omp.exe']);
    if (which.exitCode != 0) return;

    final pty = PseudoTerminal.start(
      'omp.exe',
      const [
        '--no-session',
        '--no-title',
        '--no-extensions',
        '--no-skills',
        '--no-rules',
        '--no-lsp',
      ],
      workingDirectory: Directory.current.path,
      environment: Map<String, String>.from(Platform.environment),
    );
    final output = StringBuffer();
    final ready = Completer<void>();
    final subscription = pty.out.listen((chunk) {
      output.write(chunk);
      if (!ready.isCompleted && output.toString().contains('omp v17.')) {
        ready.complete();
      }
    });
    addTearDown(() async {
      pty.kill();
      await subscription.cancel();
    });

    pty.resize(120, 40);
    await ready.future.timeout(const Duration(seconds: 20));
    expect(output.toString(), contains('omp v17.'));
    expect(output.toString(), contains('\u001b[?2026h'));
    expect(output.toString(), contains('\u001b[?2026l'));
    expect(output.toString(), isNot(contains('\u001b[?1049h')));

    pty.write('/quit\r\n');
    expect(await pty.exitCode.timeout(const Duration(seconds: 20)), isA<int>());
    await Future<void>.delayed(const Duration(milliseconds: 100));
    expect(output.toString(), contains('\u001b[?2004l'));
  });

  test('OMP extension emits same-process status events', () async {
    if (!Platform.isWindows) return;
    final which = Process.runSync('where.exe', ['omp.exe']);
    if (which.exitCode != 0) return;

    final tempDirectory = Directory.systemTemp.createTempSync(
      'ai1st-omp-status-',
    );
    final statusFile = File(
      '${tempDirectory.path}${Platform.pathSeparator}status.jsonl',
    );
    final extensionPath = File('omp-status-extension.ts').absolute.path;
    final environment = Map<String, String>.from(Platform.environment)
      ..['AI1ST_STATUS_FILE'] = statusFile.path;
    final pty = PseudoTerminal.start(
      'omp.exe',
      [
        '--no-session',
        '--no-title',
        '--no-skills',
        '--no-rules',
        '--no-lsp',
        '--extension',
        extensionPath,
      ],
      workingDirectory: Directory.current.path,
      environment: environment,
    );
    final subscription = pty.out.listen((_) {});
    addTearDown(() async {
      pty.kill();
      await subscription.cancel();
      if (tempDirectory.existsSync()) {
        tempDirectory.deleteSync(recursive: true);
      }
    });

    await waitForFileContains(statusFile, '"event":"session_start"');
    pty.write('/ai1st-permission-probe\r\n');
    await waitForFileContains(
      statusFile,
      '"event":"permission_probe_requested"',
    );
    pty.write('\r\n');
    await waitForFileContains(statusFile, '"summary":"approved"');

    pty.write('/quit\r\n');
    expect(await pty.exitCode.timeout(const Duration(seconds: 20)), isA<int>());
    expect(statusFile.readAsStringSync(), contains('"state":"stopped"'));
  });

  test('Managed OMP session consumes extension status events', () async {
    if (!Platform.isWindows) return;
    final which = Process.runSync('where.exe', ['omp.exe']);
    if (which.exitCode != 0) return;

    final statusFileName =
        'managed-status-${DateTime.now().microsecondsSinceEpoch}.jsonl';
    final statusFile = File(
      '${Directory.current.path}${Platform.pathSeparator}build'
      '${Platform.pathSeparator}$statusFileName',
    );
    final extensionPath = File('omp-status-extension.ts').absolute.path;
    final session = ManagedTerminalSession(
      spec: AgentLaunchSpec(
        name: 'Managed OMP',
        agentName: 'Oh My Pi',
        executable: 'omp.exe',
        arguments: [
          '--no-session',
          '--no-title',
          '--no-skills',
          '--no-rules',
          '--no-lsp',
          '--extension',
          extensionPath,
        ],
        statusFileName: statusFileName,
      ),
    );
    addTearDown(() {
      session.dispose();
      if (statusFile.existsSync()) statusFile.deleteSync();
    });

    await waitForSessionState(session, OmpSessionState.idle);
    session.pty.write('/ai1st-permission-probe\r\n');
    await waitForSessionState(session, OmpSessionState.waitingUser);
    session.pty.write('\r\n');
    await waitForSessionState(session, OmpSessionState.idle);

    session.pty.write('/quit\r\n');
    expect(
      await session.pty.exitCode.timeout(const Duration(seconds: 20)),
      isA<int>(),
    );
    await waitForSessionState(session, OmpSessionState.stopped);
  });

  test('OMP JSON events map to session states', () {
    final adapter = OmpJsonStatusAdapter();
    final states = [
      adapter.consume('{"type":"agent_start"}')!.state,
      adapter.consume('{"type":"turn_start"}')!.state,
      adapter.consume('{"type":"message_update"}')!.state,
      adapter.consume('{"type":"turn_end"}')!.state,
      adapter.consume('{"type":"agent_end"}')!.state,
    ];

    expect(states, [
      OmpSessionState.starting,
      OmpSessionState.working,
      OmpSessionState.working,
      OmpSessionState.completed,
      OmpSessionState.completed,
    ]);

    final waitingAdapter = OmpJsonStatusAdapter();
    expect(
      waitingAdapter.consume('{"type":"permission_request"}')!.state,
      OmpSessionState.waitingUser,
    );

    final failedAdapter = OmpJsonStatusAdapter();
    expect(
      failedAdapter.consume('{"type":"error"}')!.state,
      OmpSessionState.failed,
    );

    final acpAdapter = OmpJsonStatusAdapter();
    expect(
      acpAdapter
          .consumeAcp(
            '{"method":"session/update","params":{"update":{"sessionUpdate":"agent_message_chunk"}}}',
          )!
          .state,
      OmpSessionState.working,
    );
    expect(
      acpAdapter
          .consumeAcp(
            '{"jsonrpc":"2.0","id":5,"method":"session/request_permission","params":{}}',
          )!
          .state,
      OmpSessionState.waitingUser,
    );
    expect(
      acpAdapter
          .consumeAcp(
            '{"jsonrpc":"2.0","id":2,"result":{"stopReason":"end_turn"}}',
          )!
          .state,
      OmpSessionState.completed,
    );

    final sidecarAdapter = OmpJsonStatusAdapter();
    expect(
      sidecarAdapter
          .consumeSidecar('{"state":"idle","event":"session_start"}')!
          .state,
      OmpSessionState.idle,
    );
    expect(
      sidecarAdapter
          .consumeSidecar(
            '{"state":"waiting_user","event":"permission_probe_requested"}',
          )!
          .state,
      OmpSessionState.waitingUser,
    );
    expect(
      sidecarAdapter
          .consumeSidecar('{"state":"completed","event":"agent_end"}')!
          .state,
      OmpSessionState.completed,
    );
  });

  test('Managed session maps non-zero exit to failed', () async {
    if (!Platform.isWindows) return;
    final session = ManagedTerminalSession(
      spec: const AgentLaunchSpec(
        name: 'Failing PowerShell',
        agentName: 'PowerShell',
        executable:
            r'C:\Windows\System32\WindowsPowerShell\v1.0\powershell.exe',
        arguments: ['-NoLogo', '-NoProfile', '-Command', 'exit 7'],
      ),
    );
    addTearDown(session.dispose);

    expect(await session.pty.exitCode.timeout(const Duration(seconds: 15)), 7);
    await Future<void>.delayed(const Duration(milliseconds: 100));
    expect(session.state.value, OmpSessionState.failed);
  });

  testWidgets('switching sessions keeps both PTYs alive', (tester) async {
    await tester.binding.setSurfaceSize(const Size(850, 480));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    const testSpecs = <AgentLaunchSpec>[
      AgentLaunchSpec(
        name: 'Session A',
        agentName: 'PowerShell',
        executable:
            r'C:\Windows\System32\WindowsPowerShell\v1.0\powershell.exe',
        arguments: ['-NoLogo', '-NoProfile'],
        marker: 'AI1ST_A',
      ),
      AgentLaunchSpec(
        name: 'Session B',
        agentName: 'PowerShell',
        executable:
            r'C:\Windows\System32\WindowsPowerShell\v1.0\powershell.exe',
        arguments: ['-NoLogo', '-NoProfile'],
        marker: 'AI1ST_B',
      ),
    ];
    await tester.pumpWidget(const TerminalSpikeApp(sessionSpecs: testSpecs));
    await tester.pump(const Duration(seconds: 1));

    final sessionBTab = find.byKey(const Key('session-tab-1'));
    expect(find.textContaining('当前：Session A'), findsOneWidget);
    expect(tester.getRect(sessionBTab).right, lessThanOrEqualTo(850));
    expect(
      find.byKey(const Key('terminal-view-0'), skipOffstage: false),
      findsOneWidget,
    );
    expect(
      find.byKey(const Key('terminal-view-1'), skipOffstage: false),
      findsNothing,
    );

    await tester.tap(sessionBTab);
    await tester.pump();

    expect(find.textContaining('当前：Session B'), findsOneWidget);
    expect(
      find.byKey(const Key('terminal-view-0'), skipOffstage: false),
      findsNothing,
    );
    expect(
      find.byKey(const Key('terminal-view-1'), skipOffstage: false),
      findsOneWidget,
    );

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();
  });
}
