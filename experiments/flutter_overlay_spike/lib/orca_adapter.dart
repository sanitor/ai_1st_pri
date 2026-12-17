import 'dart:async';
import 'dart:convert';
import 'dart:io';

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
  const ProcessOrcaCommandRunner({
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
    final process = await Process.start(command, arguments);
    final output = process.stdout.transform(utf8.decoder).join();
    final errors = process.stderr.transform(utf8.decoder).join();
    final code = await process.exitCode.timeout(
      timeout,
      onTimeout: () {
        process.kill(ProcessSignal.sigkill);
        throw TimeoutException('Orca timed out');
      },
    );
    return OrcaCommandResult(
      exitCode: code,
      stdout: await output,
      stderr: await errors,
    );
  }
}

class OrcaCliMissing implements Exception {
  const OrcaCliMissing();
}

class OrcaAdapterException implements Exception {
  const OrcaAdapterException(this.message);

  final String message;

  @override
  String toString() => 'OrcaAdapterException: $message';
}

enum OrcaAgentState { working, blocked, waiting, done }

class OrcaAgentSnapshot {
  const OrcaAgentSnapshot({
    required this.paneKey,
    required this.parentPaneKey,
    required this.state,
    required this.agentType,
    required this.prompt,
    required this.taskTitle,
    required this.displayName,
    required this.lastAssistantMessage,
    required this.toolName,
    required this.toolInput,
    required this.interrupted,
    required this.stateStartedAt,
    required this.updatedAt,
  });

  factory OrcaAgentSnapshot.fromJson(Map<String, Object?> json) =>
      OrcaAgentSnapshot(
        paneKey: _requiredString(json, 'paneKey'),
        parentPaneKey: _optionalString(json['parentPaneKey']),
        state:
            OrcaAgentState.values.asNameMap()[_requiredString(json, 'state')] ??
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

  final String paneKey;
  final String? parentPaneKey;
  final OrcaAgentState state;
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

class OrcaWorktreeSnapshot {
  const OrcaWorktreeSnapshot({
    required this.worktreeId,
    required this.displayName,
    required this.status,
    this.repo,
    this.repoId,
    required this.unread,
    required this.agents,
  });

  factory OrcaWorktreeSnapshot.fromJson(Map<String, Object?> json) =>
      OrcaWorktreeSnapshot(
        worktreeId: _requiredString(json, 'worktreeId'),
        displayName: _requiredString(json, 'displayName'),
        status: _requiredString(json, 'status'),
        repo: _optionalString(json['repo']),
        repoId: _optionalString(json['repoId']),
        unread: json['unread'] == true,
        agents: _jsonList(json, 'agents')
            .map(_jsonObject)
            .map(OrcaAgentSnapshot.fromJson)
            .toList(growable: false),
      );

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
  String get projectName =>
      repo?.split(RegExp(r'[/\\]')).where((s) => s.isNotEmpty).lastOrNull ??
      '未命名项目';
  final bool unread;
  final List<OrcaAgentSnapshot> agents;
}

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

class OrcaSessionSnapshot {
  const OrcaSessionSnapshot({
    required this.worktree,
    required this.agent,
    required this.terminalHandle,
  });

  final OrcaWorktreeSnapshot worktree;
  final OrcaAgentSnapshot agent;
  final String? terminalHandle;

  String get id => '${worktree.worktreeId}:${agent.paneKey}';
}

class OrcaSnapshot {
  const OrcaSnapshot({required this.sessions});

  final List<OrcaSessionSnapshot> sessions;
}

class OrcaAdapter {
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

  Future<OrcaSnapshot> loadSnapshot() async {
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
        .map(OrcaWorktreeSnapshot.fromJson)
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
    return OrcaSnapshot(
      sessions: [
        for (final worktree in worktrees)
          for (final agent in worktree.agents)
            OrcaSessionSnapshot(
              worktree: worktree,
              agent: agent,
              terminalHandle:
                  terminalByPane['${worktree.worktreeId}:${agent.paneKey}'],
            ),
      ],
    );
  }

  Future<void> focusSession(OrcaSessionSnapshot session) async {
    for (var attempt = 0; attempt < 2; attempt++) {
      final handle = await _resolveHandle(session);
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
        if (envelope['ok'] == true &&
            _resultObject(envelope)['navigated'] == true) {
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

  Future<String> _resolveHandle(OrcaSessionSnapshot session) async {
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
