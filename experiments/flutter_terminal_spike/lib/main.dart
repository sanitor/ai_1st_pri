import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:pty2/pty2.dart';
import 'package:xterm/xterm.dart';
import 'package:ai_1st_school_terminal/omp_status.dart';

void main() {
  runApp(const TerminalSpikeApp());
}

class AgentLaunchSpec {
  const AgentLaunchSpec({
    required this.name,
    required this.agentName,
    required this.executable,
    required this.arguments,
    this.marker,
    this.statusFileName,
  });

  final String name;
  final String agentName;
  final String executable;
  final List<String> arguments;
  final String? marker;
  final String? statusFileName;

  static const ohMyPiSessions = <AgentLaunchSpec>[
    AgentLaunchSpec(
      name: 'OMP Session A',
      agentName: 'Oh My Pi',
      executable: 'omp.exe',
      arguments: [
        '--no-session',
        '--no-title',
        '--no-skills',
        '--no-rules',
        '--no-lsp',
        '--extension',
        './omp-status-extension.ts',
      ],
      statusFileName: 'omp-session-a-status.jsonl',
    ),
    AgentLaunchSpec(
      name: 'OMP Session B',
      agentName: 'Oh My Pi',
      executable: 'omp.exe',
      arguments: [
        '--no-session',
        '--no-title',
        '--no-skills',
        '--no-rules',
        '--no-lsp',
        '--extension',
        './omp-status-extension.ts',
      ],
      statusFileName: 'omp-session-b-status.jsonl',
    ),
  ];
}

class TerminalSpikeApp extends StatelessWidget {
  const TerminalSpikeApp({super.key, this.sessionSpecs});

  final List<AgentLaunchSpec>? sessionSpecs;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'AI 一小 · Oh My Pi Terminal Spike',
      theme: ThemeData(
        brightness: Brightness.dark,
        colorSchemeSeed: const Color(0xFF7567E8),
      ),
      home: TerminalWorkspace(sessionSpecs: sessionSpecs),
    );
  }
}

class ManagedTerminalSession {
  ManagedTerminalSession({required this.spec}) {
    _start();
  }

  final AgentLaunchSpec spec;
  String get name => spec.name;
  final terminal = Terminal(
    maxLines: 10000,
    platform: TerminalTargetPlatform.windows,
  );
  final controller = TerminalController();
  final focusNode = FocusNode();

  late final PseudoTerminal pty;
  StreamSubscription<String>? _outputSubscription;
  int? exitCode;
  int probeCount = 0;
  final state = ValueNotifier<OmpSessionState>(OmpSessionState.starting);
  final _statusAdapter = OmpJsonStatusAdapter();
  Timer? _statusTimer;
  String? _statusFilePath;
  int _statusOffset = 0;
  bool _disposed = false;

  void _start() {
    final environment = Map<String, String>.from(Platform.environment);
    final statusFileName = spec.statusFileName;
    if (statusFileName != null) {
      final statusFile = File(
        '${Directory.current.path}${Platform.pathSeparator}build'
        '${Platform.pathSeparator}$statusFileName',
      );
      if (statusFile.existsSync()) statusFile.deleteSync();
      _statusFilePath = statusFile.path;
      environment['AI1ST_STATUS_FILE'] = statusFile.path;
    }

    pty = PseudoTerminal.start(
      spec.executable,
      spec.arguments,
      workingDirectory: Directory.current.path,
      environment: environment,
    );

    _outputSubscription = pty.out.listen(
      terminal.write,
      onError: (Object error, StackTrace stackTrace) {
        terminal.write('\r\nPTY output error: $error\r\n');
      },
    );
    terminal.onOutput = pty.write;
    terminal.onResize = (width, height, pixelWidth, pixelHeight) {
      if (width > 0 && height > 0) {
        pty.resize(width, height);
      }
    };
    unawaited(
      pty.exitCode.then((code) {
        exitCode = code;
        if (!_disposed) {
          state.value = code == 0
              ? OmpSessionState.stopped
              : OmpSessionState.failed;
        }
        terminal.write('\r\n[${spec.name} exited with code $code]\r\n');
      }),
    );
    if (_statusFilePath != null) {
      _statusTimer = Timer.periodic(
        const Duration(milliseconds: 150),
        (_) => _pollStatus(),
      );
    }
    if (spec.marker != null) {
      Timer(const Duration(milliseconds: 350), sendProbe);
    }
  }

  void sendProbe() {
    final marker = spec.marker;
    if (marker == null) return;

    probeCount++;
    final message = '${marker}_PROBE_$probeCount 中文 ✓';
    pty.write(
      '[Console]::OutputEncoding = [System.Text.UTF8Encoding]::new(); '
      'Write-Host "\$([char]27)[32m$message\$([char]27)[0m"\r\n',
    );
  }

  void _pollStatus() {
    if (_disposed || _statusFilePath == null) return;
    try {
      final content = File(_statusFilePath!).readAsStringSync();
      if (content.length < _statusOffset) _statusOffset = 0;
      if (content.length == _statusOffset) return;

      final newContent = content.substring(_statusOffset);
      _statusOffset = content.length;
      for (final line in newContent.split('\n')) {
        if (line.isEmpty) continue;
        final event = _statusAdapter.consumeSidecar(line);
        if (event != null && state.value != event.state) {
          state.value = event.state;
        }
      }
    } on FileSystemException {
      // The extension creates the status file after the OMP session starts.
    }
  }

  void dispose() {
    _disposed = true;
    _statusTimer?.cancel();
    unawaited(_outputSubscription?.cancel());
    pty.kill();
    controller.dispose();
    focusNode.dispose();
    state.dispose();
  }
}

String _stateLabel(OmpSessionState state) => switch (state) {
  OmpSessionState.starting => '启动中',
  OmpSessionState.idle => '空闲',
  OmpSessionState.working => '工作中',
  OmpSessionState.waitingUser => '等待用户',
  OmpSessionState.completed => '已完成',
  OmpSessionState.failed => '失败',
  OmpSessionState.stopped => '已停止',
  OmpSessionState.unknown => '未知',
};

class TerminalWorkspace extends StatefulWidget {
  const TerminalWorkspace({super.key, this.sessionSpecs});

  final List<AgentLaunchSpec>? sessionSpecs;

  @override
  State<TerminalWorkspace> createState() => _TerminalWorkspaceState();
}

class _TerminalWorkspaceState extends State<TerminalWorkspace> {
  late final List<ManagedTerminalSession> _sessions;
  int _activeIndex = 0;

  @override
  void initState() {
    super.initState();
    final specs = widget.sessionSpecs ?? AgentLaunchSpec.ohMyPiSessions;
    _sessions = [for (final spec in specs) ManagedTerminalSession(spec: spec)];
    Timer(const Duration(milliseconds: 500), () {
      if (mounted) _sessions[_activeIndex].focusNode.requestFocus();
    });
  }

  @override
  void dispose() {
    for (final session in _sessions) {
      session.dispose();
    }
    super.dispose();
  }

  void _selectSession(int index) {
    setState(() => _activeIndex = index);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _sessions[index].focusNode.requestFocus();
    });
  }

  Widget _buildTerminalView(int index) {
    final session = _sessions[index];
    return ColoredBox(
      color: const Color(0xFF101018),
      child: TerminalView(
        session.terminal,
        key: Key('terminal-view-$index'),
        controller: session.controller,
        focusNode: session.focusNode,
        autofocus: false,
        hardwareKeyboardOnly: true,
        padding: const EdgeInsets.all(8),
        onSecondaryTapDown: (details, offset) async {
          final selection = session.controller.selection;
          if (selection != null) {
            final text = session.terminal.buffer.getText(selection);
            session.controller.clearSelection();
            await Clipboard.setData(ClipboardData(text: text));
            return;
          }
          final data = await Clipboard.getData('text/plain');
          if (data?.text case final text?) {
            session.terminal.paste(text);
          }
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final active = _sessions[_activeIndex];
    return Scaffold(
      appBar: AppBar(title: const Text('AI 一小 · Oh My Pi Terminal Spike')),
      body: Column(
        children: [
          Material(
            color: const Color(0xFF27233E),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              child: Row(
                children: [
                  for (var index = 0; index < _sessions.length; index++)
                    Padding(
                      padding: const EdgeInsets.only(right: 8),
                      child: FilledButton.tonal(
                        key: Key('session-tab-$index'),
                        style: ButtonStyle(
                          backgroundColor: WidgetStatePropertyAll(
                            _activeIndex == index
                                ? const Color(0xFF7567E8)
                                : const Color(0xFF39344F),
                          ),
                        ),
                        onPressed: () => _selectSession(index),
                        child: Text(_sessions[index].name),
                      ),
                    ),
                  const SizedBox(width: 4),
                  Expanded(
                    child: ValueListenableBuilder<OmpSessionState>(
                      valueListenable: active.state,
                      builder: (context, status, child) => Text(
                        '当前：${active.name} · ${active.spec.agentName} · '
                        '状态：${_stateLabel(status)} · '
                        '${_sessions.length} 个 PTY 同时运行',
                        key: const Key('active-session-label'),
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ),
                  for (var index = 0; index < _sessions.length; index++)
                    IconButton.filledTonal(
                      key: Key('probe-session-$index'),
                      tooltip: _sessions[index].spec.marker == null
                          ? '${_sessions[index].name} 不支持 probe'
                          : '向 ${_sessions[index].name} 写入 probe',
                      onPressed: _sessions[index].spec.marker == null
                          ? null
                          : _sessions[index].sendProbe,
                      icon: Text(
                        _sessions[index].spec.marker?.substring(0, 1) ?? '·',
                      ),
                    ),
                ],
              ),
            ),
          ),
          Expanded(child: _buildTerminalView(_activeIndex)),
        ],
      ),
    );
  }
}
