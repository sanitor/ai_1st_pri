import 'cli_commands.dart';
import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'session.dart';
export 'session.dart';

abstract interface class OrcaCommandRunner {
  Future<OrcaCommandResult> run(List<String> arguments);
}

class OrcaCommandResult {
  const OrcaCommandResult({
    required this.exitCode,
    required this.stdout,
    required this.stderr,
  });

  final int exitCode;
  final String stdout;
  final String stderr;
}

class ProcessOrcaCommandRunner implements OrcaCommandRunner {
  final commands = CliCommands();
  ProcessOrcaCommandRunner({
    this.executable,
    this.timeout = const Duration(seconds: 10),
  });
  final String? executable;
  final Duration timeout;

  // Finder applications do not inherit the terminal's Homebrew PATH.
  static String resolveMacExecutable({
    required String? home,
    required bool Function(String) exists,
  }) {
    for (final path in [
      '/Applications/Orca.app/Contents/Resources/bin/orca',
      if (home != null)
        '$home/Applications/Orca.app/Contents/Resources/bin/orca',
      '/opt/homebrew/bin/orca',
      '/usr/local/bin/orca',
    ]) {
      if (exists(path)) return path;
    }
    return 'orca';
  }

  @override
  Future<OrcaCommandResult> run(List<String> arguments) async {
    final command =
        executable ??
        (Platform.isMacOS
            ? resolveMacExecutable(
                home: Platform.environment['HOME'],
                exists: (p) => File(p).existsSync(),
              )
            : 'orca');
    final result = await commands.run(command, arguments, timeout);
    return OrcaCommandResult(
      exitCode: result.exitCode,
      stdout: result.stdout,
      stderr: result.stderr,
    );
  }
}

class OrcaCliMissing extends SourceUnavailable {
  const OrcaCliMissing();
}

class OrcaAdapterException implements Exception {
  const OrcaAdapterException(this.message);

  final String message;

  @override
  String toString() => 'OrcaAdapterException: $message';
}

AgentSnapshot parseOrcaAgent(Map<String, Object?> json) => AgentSnapshot(
  paneKey: _requiredString(json, 'paneKey'),
  parentPaneKey: _optionalString(json['parentPaneKey']),
  state:
      const {
        'working': AgentState.working,
        'done': AgentState.done,
        'waiting': AgentState.waiting,
        'blocked': AgentState.blocked,
      }[_requiredString(json, 'state')] ??
      (throw const FormatException('Unsupported Orca agent state')),
  agentType: _optionalString(json['agentType']),
  prompt: _optionalString(json['prompt']) ?? '',
  taskTitle: _optionalString(json['taskTitle']),
  displayName: _optionalString(json['displayName']),
  lastAssistantMessage: _optionalString(json['lastAssistantMessage']),
  toolName: _optionalString(json['toolName']),
  toolInput: _optionalString(json['toolInput']),
  interrupted: json['interrupted'] == true,
  stateStartedAt: _requiredInt(json, 'stateStartedAt'),
  updatedAt: _requiredInt(json, 'updatedAt'),
);

WorkspaceSnapshot parseOrcaWorkspace(Map<String, Object?> json) =>
    WorkspaceSnapshot(
      worktreeId: _requiredString(json, 'worktreeId'),
      displayName: _requiredString(json, 'displayName'),
      status: _requiredString(json, 'status'),
      repo: _optionalString(json['repo']),
      repoId: _optionalString(json['repoId']),
      unread: json['unread'] == true,
      agents: _jsonList(
        json,
        'agents',
      ).map(_jsonObject).map(parseOrcaAgent).toList(growable: false),
    );

class OrcaTerminalSnapshot {
  const OrcaTerminalSnapshot({
    required this.handle,
    required this.worktreeId,
    required this.tabId,
    required this.leafId,
    required this.connected,
  });

  factory OrcaTerminalSnapshot.fromJson(Map<String, Object?> json) =>
      OrcaTerminalSnapshot(
        handle: _requiredString(json, 'handle'),
        worktreeId: _requiredString(json, 'worktreeId'),
        tabId: _requiredString(json, 'tabId'),
        leafId: _requiredString(json, 'leafId'),
        connected: json['connected'] == true && json['orphaned'] != true,
      );

  final String handle;
  final String worktreeId;
  final String tabId;
  final String leafId;
  final bool connected;

  String get paneKey => '$tabId:$leafId';
}

class OrcaAdapter implements SessionAdapter {
  @override
  SessionSource get source => SessionSource.orca;
  int _generation = 0;
  @override
  void close() {
    _generation++;
    if (_runner is ProcessOrcaCommandRunner) {
      _runner.commands.cancel();
    }
  }

  OrcaAdapter({
    OrcaCommandRunner? runner,
    this.commandTimeout = const Duration(seconds: 10),
  }) : _runner = runner ?? ProcessOrcaCommandRunner(timeout: commandTimeout);

  final OrcaCommandRunner _runner;
  final Duration commandTimeout;

  Future<void> ensureRuntime() async {
    final status = await _run(const ['status', '--json'], allowFailure: true);
    if (status.exitCode == 0 && _runtimeReachable(status.stdout)) return;
    await _run(const ['open', '--json']);
    final ready = await _run(const ['status', '--json']);
    if (!_runtimeReachable(ready.stdout)) {
      throw const OrcaAdapterException(
        'Orca runtime did not become reachable.',
      );
    }
  }

  bool _runtimeReachable(String stdout) {
    final envelope = _jsonObject(jsonDecode(stdout));
    final result = _resultObject(envelope);
    final runtime = _jsonObject(result['runtime']);
    return runtime['reachable'] == true;
  }

  @override
  Future<SessionList> loadSnapshot() async {
    final generation = _generation;
    final status = await _run(const ['status', '--json']);
    if (generation != _generation) throw const SourceUnavailable();
    final payload = _resultObject(_jsonObject(jsonDecode(status.stdout)));
    final runtime = _jsonObject(payload['runtime']);
    if (runtime['reachable'] == false) {
      throw const OrcaAdapterException('Orca offline');
    }
    final warning = source.checkVersion(runtime['appVersion']);
    final results = await Future.wait([
      _run(const ['worktree', 'ps', '--json']),
      _run(const ['terminal', 'list', '--json']),
    ]);
    final worktreePayload = _resultObject(
      _jsonObject(jsonDecode(results[0].stdout)),
    );
    final terminalPayload = _resultObject(
      _jsonObject(jsonDecode(results[1].stdout)),
    );
    final worktrees = _jsonList(worktreePayload, 'worktrees')
        .map(_jsonObject)
        .where((row) => row['isArchived'] != true)
        .map(parseOrcaWorkspace)
        .toList(growable: false);
    final terminals = _jsonList(terminalPayload, 'terminals')
        .map(_jsonObject)
        .map(OrcaTerminalSnapshot.fromJson)
        .where((terminal) => terminal.connected)
        .toList(growable: false);
    final terminalByPane = <String, String?>{};
    for (final terminal in terminals) {
      final key = '${terminal.worktreeId}:${terminal.paneKey}';
      terminalByPane[key] = terminalByPane.containsKey(key)
          ? null
          : terminal.handle;
    }
    return SessionList(
      versionWarning: warning,
      sessions: [
        for (final worktree in worktrees)
          for (final agent in worktree.agents)
            SessionSnapshot(
              worktree: worktree,
              agent: agent,
              terminalHandle:
                  terminalByPane['${worktree.worktreeId}:${agent.paneKey}'],
            ),
      ],
    );
  }

  @override
  Future<void> focusSession(SessionSnapshot session) async {
    if (session.source != SessionSource.orca) {
      throw const OrcaAdapterException("Unexpected source");
    }
    final generation = _generation;
    for (var attempt = 0; attempt < 2; attempt++) {
      if (_generation != generation) throw const SourceUnavailable();
      final handle = await _resolveHandle(session);
      if (_generation != generation) throw const SourceUnavailable();
      final result = await _run([
        'terminal',
        'switch',
        '--terminal',
        handle,
        '--json',
      ], allowFailure: true);
      if (result.exitCode != 0) continue;
      try {
        final envelope = _jsonObject(jsonDecode(result.stdout));
        if (envelope['ok'] != true) continue;
        final payload = _resultObject(envelope);
        // Orca 1.4.232 nests its receipt under result.focus.
        final focus = payload.containsKey('focus')
            ? _jsonObject(payload['focus'])
            : payload;
        if (focus['navigated'] == true &&
            (!focus.containsKey('handle') || focus['handle'] == handle) &&
            (!focus.containsKey('worktreeId') ||
                focus['worktreeId'] == session.worktree.worktreeId)) {
          return;
        }
      } on FormatException {
        // An incomplete receipt cannot confirm navigation.
      }
    }
    throw const OrcaAdapterException(
      'Orca did not confirm terminal navigation.',
    );
  }

  Future<String> _resolveHandle(SessionSnapshot session) async {
    final snapshot = await loadSnapshot();
    final current = snapshot.sessions.where(
      (candidate) => candidate.id == session.id,
    );
    if (current.length != 1 || current.single.terminalHandle == null) {
      throw const OrcaAdapterException('The Orca terminal no longer exists.');
    }
    return current.single.terminalHandle!;
  }

  Future<OrcaCommandResult> _run(
    List<String> arguments, {
    bool allowFailure = false,
  }) async {
    OrcaCommandResult result;
    try {
      result = await _runner.run(arguments).timeout(commandTimeout);
    } on TimeoutException {
      throw OrcaAdapterException(
        'Orca command timed out: ${arguments.join(' ')}',
      );
    } on ProcessException catch (error) {
      if (error.errorCode == 2) throw const OrcaCliMissing();
      throw OrcaAdapterException(error.message);
    }
    if (!allowFailure && result.exitCode != 0) {
      throw OrcaAdapterException(_errorMessage(result));
    }
    return result;
  }

  String _errorMessage(OrcaCommandResult result) {
    final stderr = result.stderr.trim();
    final stdout = result.stdout.trim();
    if (stderr.isNotEmpty) return stderr;
    if (stdout.isNotEmpty) return stdout;
    return 'Orca command failed with exit code ${result.exitCode}.';
  }
}

Map<String, Object?> _resultObject(Map<String, Object?> envelope) {
  if (envelope['ok'] == false) {
    throw const OrcaAdapterException('Orca request failed.');
  }
  final result = envelope['result'];
  return result == null ? envelope : _jsonObject(result);
}

Map<String, Object?> _jsonObject(Object? value) {
  if (value is! Map<String, Object?>) {
    throw const FormatException('Expected a JSON object from Orca.');
  }
  return value;
}

List<Object?> _jsonList(Map<String, Object?> json, String key) {
  final value = json[key];
  if (value is! List<Object?>) {
    throw FormatException('Orca JSON is missing $key[].');
  }
  return value;
}

String _requiredString(Map<String, Object?> json, String key) {
  final value = json[key];
  if (value is! String || value.isEmpty) {
    throw FormatException('Orca JSON is missing $key.');
  }
  return value;
}

String? _optionalString(Object? value) =>
    value is String && value.isNotEmpty ? value : null;

int _requiredInt(Map<String, Object?> json, String key) {
  final value = json[key];
  if (value is! int) throw FormatException('Orca JSON is missing $key.');
  return value;
}
