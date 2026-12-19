import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:window_manager/window_manager.dart';
import 'session_seat.dart';
import 'classroom.dart';
import 'classroom_settings.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'doll.dart';
import 'orca_adapter.dart';

const _windowSize = Size(300, 800);
const _overlayChannel = MethodChannel('ai1st/overlay');

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await windowManager.ensureInitialized();

  const options = WindowOptions(
    size: _windowSize,
    alwaysOnTop: true,
    backgroundColor: Colors.transparent,
    skipTaskbar: true,
    title: 'AI 一小 Legacy',
    titleBarStyle: TitleBarStyle.hidden,
    windowButtonVisibility: false,
  );

  final nativeOverlay =
      defaultTargetPlatform == TargetPlatform.macOS ||
      defaultTargetPlatform == TargetPlatform.windows;
  windowManager.waitUntilReadyToShow(options, () async {
    if (defaultTargetPlatform == TargetPlatform.windows) {
      await windowManager.setAsFrameless();
      await windowManager.setHasShadow(false);
    }
    if (nativeOverlay) {
      await _overlayChannel.invokeMethod('dockPrimary');
    } else {
      await windowManager.setSize(const Size(640, 800));
      await windowManager.setAlignment(Alignment.centerRight);
    }
    await windowManager.setResizable(false);

    await windowManager.show(inactive: true);
  });

  final preferences = SharedPreferencesAsync();
  final settings = await ClassroomSettings.load(preferences);
  runApp(
    DesktopClassroom(
      settings: settings,
      preferences: preferences,
      rig: await DollRig.load(),
      adapter: OrcaAdapter(),
      revealOrca: nativeOverlay
          ? () => _overlayChannel.invokeMethod<void>('revealOrca')
          : null,
    ),
  );
}

enum OverlayMode { expanded, compact }

class OrcaOverlayApp extends StatefulWidget {
  const OrcaOverlayApp({required this.adapter, super.key});

  final OrcaAdapter adapter;

  @override
  State<OrcaOverlayApp> createState() => _OrcaOverlayAppState();
}

class _OrcaOverlayAppState extends State<OrcaOverlayApp> {
  List<SessionPreview> _sessions = const [];
  Timer? _pollTimer;
  bool _loading = false;
  String _snapshotSignature = '';

  @override
  void initState() {
    super.initState();
    unawaited(_start());
  }

  Future<void> _start() async {
    try {
      await widget.adapter.ensureRuntime();
      await _refresh();
      _pollTimer = Timer.periodic(
        const Duration(seconds: 1),
        (_) => unawaited(_refresh()),
      );
    } catch (error) {
      debugPrint('Orca unavailable: $error');
    }
  }

  Future<void> _refresh() async {
    if (_loading) return;
    _loading = true;
    try {
      final snapshot = await widget.adapter.loadSnapshot();
      if (!mounted) return;
      final nextSessions = snapshot.sessions
          .map(SessionPreview.fromOrca)
          .toList(growable: false);
      final signature = nextSessions
          .map(
            (session) =>
                '${session.id}:${session.state.name}:${session.attention}:${session.agent}',
          )
          .join('|');
      if (signature == _snapshotSignature) return;
      _snapshotSignature = signature;
      setState(() => _sessions = nextSessions);
    } catch (error) {
      debugPrint('Orca snapshot failed: $error');
    } finally {
      _loading = false;
    }
  }

  @override
  void dispose() {
    _pollTimer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => OverlayApp(
    sessions: _sessions,
    onSessionSelected: (session) async {
      final source = session.orcaSession;
      if (source == null) return;
      try {
        await widget.adapter.focusSession(source);
        debugPrint('Focused Orca terminal for ${session.id}');
      } catch (error) {
        debugPrint('Orca focus failed: $error');
      }
    },
  );
}

enum SessionVisualState { idle, working, waiting, completed, failed, stopped }

class SessionPreview {
  const SessionPreview({
    required this.id,
    required this.name,
    required this.agent,
    required this.attention,
    this.state = SessionVisualState.working,
    this.orcaSession,
  });

  factory SessionPreview.fromOrca(SessionSnapshot session) {
    final agent = session.agent;
    final visualState = agent.interrupted
        ? SessionVisualState.failed
        : switch (agent.state) {
            AgentState.working => SessionVisualState.working,
            AgentState.blocked ||
            AgentState.waiting => SessionVisualState.waiting,
            AgentState.done => SessionVisualState.completed,
            AgentState.idle => SessionVisualState.idle,
          };
    return SessionPreview(
      id: session.id,
      name:
          agent.displayName ?? agent.taskTitle ?? session.worktree.displayName,
      agent: agent.agentType ?? 'Agent',
      attention:
          agent.interrupted ||
          agent.state == AgentState.blocked ||
          agent.state == AgentState.waiting ||
          (agent.state == AgentState.done && session.worktree.unread),
      state: visualState,
      orcaSession: session,
    );
  }

  final String id;
  final String name;
  final String agent;
  final bool attention;
  final SessionVisualState state;
  final SessionSnapshot? orcaSession;

  SessionPreview withAttention(bool value) => SessionPreview(
    id: id,
    name: name,
    agent: agent,
    attention: value,
    state: value ? SessionVisualState.waiting : state,
    orcaSession: orcaSession,
  );
}

const _sessionNames = ['小派', '阿码', '克劳德', '小欧'];

List<SessionPreview> _fakeSessions(int attentionCount) => List.generate(
  _sessionNames.length,
  (index) => SessionPreview(
    id: 'session-$index',
    name: _sessionNames[index],
    agent: index.isEven ? 'Oh My Pi' : 'Codex',
    attention: index < attentionCount,
  ),
);

class OverlayApp extends StatelessWidget {
  const OverlayApp({
    super.key,
    this.initialMode = OverlayMode.expanded,
    this.initialAttentionCount = 3,
    this.showDebugControls = false,
    this.sessions,
    this.onSessionSelected,
  });

  final OverlayMode initialMode;
  final int initialAttentionCount;
  final bool showDebugControls;
  final List<SessionPreview>? sessions;
  final ValueChanged<SessionPreview>? onSessionSelected;
  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(
          seedColor: const Color(0xFF5A4BC7),
          brightness: Brightness.dark,
        ),
        fontFamily: 'Segoe UI',
      ),
      home: OverlaySurface(
        initialMode: initialMode,
        initialAttentionCount: initialAttentionCount,
        showDebugControls: showDebugControls,
        sessions: sessions,
        onSessionSelected: onSessionSelected,
      ),
    );
  }
}

class OverlaySurface extends StatefulWidget {
  const OverlaySurface({
    super.key,
    required this.initialMode,
    required this.initialAttentionCount,
    required this.showDebugControls,
    required this.sessions,
    required this.onSessionSelected,
  });

  final OverlayMode initialMode;
  final int initialAttentionCount;
  final bool showDebugControls;
  final List<SessionPreview>? sessions;
  final ValueChanged<SessionPreview>? onSessionSelected;
  @override
  State<OverlaySurface> createState() => _OverlaySurfaceState();
}

class _OverlaySurfaceState extends State<OverlaySurface> with WindowListener {
  late OverlayMode _mode;
  late int _attentionCount;
  String? _selectedSession;

  @override
  void initState() {
    super.initState();
    _mode = widget.initialMode;
    _attentionCount = widget.initialAttentionCount;
    windowManager.addListener(this);
  }

  @override
  void dispose() {
    windowManager.removeListener(this);
    super.dispose();
  }

  @override
  void onWindowClose() {
    if (_mode != OverlayMode.compact) {
      setState(() => _mode = OverlayMode.compact);
    }
  }

  void _selectSession(SessionPreview session) {
    setState(() => _selectedSession = session.id);
    widget.onSessionSelected?.call(session);
  }

  void _setMode(OverlayMode mode) {
    setState(() => _mode = mode);
  }

  void _setAttentionCount(int count) {
    if (widget.sessions != null) return;
    setState(() => _attentionCount = count.clamp(0, _sessionNames.length));
  }

  void _publishInteractiveRegions(BuildContext context, int visibleCount) {
    final size = _windowSize;
    final compact = _mode == OverlayMode.compact;
    final columnWidth = compact ? 118.0 : 220.0;
    final contentTop = widget.showDebugControls ? 118.0 : 12.0;
    final contentHeight = math.max(0, size.height - contentTop - 12);
    final itemHeight = visibleCount == 0
        ? 0.0
        : compact
        ? 112.0
        : 230.0;
    final preferredStep = compact ? 72.0 : 205.0;
    final availableStep = visibleCount <= 1
        ? 0.0
        : math.max(0, contentHeight - itemHeight) / (visibleCount - 1);
    final step = math.min(preferredStep, availableStep);
    final regions = <Map<String, int>>[
      if (widget.showDebugControls) _region(12, 12, size.width - 30, 100),
      _region(size.width - 14, 0, 14, size.height),
    ];
    for (var index = 0; index < visibleCount; index++) {
      regions.add(
        _region(
          size.width - 12 - columnWidth,
          contentTop + index * step,
          columnWidth,
          itemHeight,
        ),
      );
    }
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      unawaited(_sendInteractiveRegions(regions));
    });
  }

  Map<String, int> _region(double x, double y, double width, double height) {
    return {
      'x': x.round(),
      'y': y.round(),
      'width': width.round(),
      'height': height.round(),
    };
  }

  Future<void> _sendInteractiveRegions(List<Map<String, int>> regions) async {
    try {
      final accepted = await _overlayChannel.invokeMethod<int>(
        'setInteractiveRegions',
        regions,
      );
      debugPrint('Native hit-test regions: $accepted ${regions.take(3)}');
    } on MissingPluginException {
      // Widget tests do not load the Windows hit-test bridge.
    }
  }

  @override
  Widget build(BuildContext context) {
    final sessions = widget.sessions ?? _fakeSessions(_attentionCount);
    final visibleSessions = _mode == OverlayMode.expanded
        ? sessions
        : sessions.where((session) => session.attention).toList();
    _publishInteractiveRegions(context, visibleSessions.length);
    final designScale = defaultTargetPlatform == TargetPlatform.windows
        ? 1 / MediaQuery.devicePixelRatioOf(context)
        : 1.0;

    return SizedBox.expand(
      child: Transform.scale(
        scale: designScale,
        alignment: Alignment.topLeft,
        child: SizedBox.fromSize(
          size: _windowSize,
          child: ColoredBox(
            color: Colors.transparent,
            child: Stack(
              children: [
                Positioned.fill(
                  right: 0,
                  child: Align(
                    alignment: Alignment.centerRight,
                    child: _GlowEdge(
                      onTap: () => _setMode(OverlayMode.expanded),
                    ),
                  ),
                ),
                if (widget.showDebugControls)
                  Positioned(
                    top: 12,
                    right: 18,
                    child: _InteractiveRegion(
                      child: _DebugPanel(
                        mode: _mode,
                        attentionCount: _attentionCount,
                        selectedSession: _selectedSession,
                        onModeChanged: _setMode,
                        onAttentionCountChanged: _setAttentionCount,
                      ),
                    ),
                  ),
                Positioned(
                  top: widget.showDebugControls ? 118 : 12,
                  right: 12,
                  bottom: 12,
                  width: _mode == OverlayMode.expanded ? 220 : 118,
                  child: CompressedStudentColumn(
                    key: ValueKey('${_mode.name}-${visibleSessions.length}'),
                    sessions: visibleSessions,
                    compact: _mode == OverlayMode.compact,
                    selectedSession: _selectedSession,
                    onSelected: _selectSession,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _DebugPanel extends StatelessWidget {
  const _DebugPanel({
    required this.mode,
    required this.attentionCount,
    required this.selectedSession,
    required this.onModeChanged,
    required this.onAttentionCountChanged,
  });

  final OverlayMode mode;
  final int attentionCount;
  final String? selectedSession;
  final ValueChanged<OverlayMode> onModeChanged;
  final ValueChanged<int> onAttentionCountChanged;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        color: const Color(0xE6242038),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: const Color(0x665B52A8)),
      ),
      child: Padding(
        padding: const EdgeInsets.all(8),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            SegmentedButton<OverlayMode>(
              showSelectedIcon: false,
              segments: const [
                ButtonSegment(value: OverlayMode.expanded, label: Text('展开')),
                ButtonSegment(value: OverlayMode.compact, label: Text('缩小')),
              ],
              selected: {mode},
              onSelectionChanged: (selection) => onModeChanged(selection.first),
            ),
            const SizedBox(height: 6),
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                IconButton(
                  key: const Key('attention-decrease'),
                  visualDensity: VisualDensity.compact,
                  onPressed: attentionCount > 0
                      ? () => onAttentionCountChanged(attentionCount - 1)
                      : null,
                  icon: const Icon(Icons.remove),
                ),
                Text('举手 $attentionCount', key: const Key('attention-count')),
                IconButton(
                  key: const Key('attention-increase'),
                  visualDensity: VisualDensity.compact,
                  onPressed: attentionCount < _sessionNames.length
                      ? () => onAttentionCountChanged(attentionCount + 1)
                      : null,
                  icon: const Icon(Icons.add),
                ),
              ],
            ),
            if (selectedSession != null)
              Text(
                '已选择 $selectedSession',
                key: const Key('selected-session'),
                style: Theme.of(context).textTheme.labelSmall,
              ),
          ],
        ),
      ),
    );
  }
}

class CompressedStudentColumn extends StatelessWidget {
  const CompressedStudentColumn({
    super.key,
    required this.sessions,
    required this.compact,
    required this.selectedSession,
    required this.onSelected,
  });

  final List<SessionPreview> sessions;
  final bool compact;
  final String? selectedSession;
  final ValueChanged<SessionPreview> onSelected;

  @override
  Widget build(BuildContext context) {
    if (sessions.isEmpty) {
      return const SizedBox.expand(key: Key('empty-student-list'));
    }

    return LayoutBuilder(
      builder: (context, constraints) {
        final itemHeight = compact ? 112.0 : 230.0;
        final preferredStep = compact ? 72.0 : 155.0;
        final availableStep = sessions.length == 1
            ? 0.0
            : math.max(0, constraints.maxHeight - itemHeight) /
                  (sessions.length - 1);
        final step = math.min(preferredStep, availableStep);
        final dense = step < 130;

        return Stack(
          clipBehavior: Clip.none,
          children: [
            for (var index = 0; index < sessions.length; index++)
              Positioned(
                key: Key('student-position-${sessions[index].id}'),
                top: index * step,
                right: 0,
                width: constraints.maxWidth,
                height: itemHeight,
                child: _InteractiveRegion(
                  child: StudentCard(
                    session: sessions[index],
                    compact: compact,
                    dense: dense,
                    selected: sessions[index].id == selectedSession,
                    onTap: () => onSelected(sessions[index]),
                  ),
                ),
              ),
          ],
        );
      },
    );
  }
}

class StudentCard extends StatelessWidget {
  const StudentCard({
    super.key,
    required this.session,
    required this.compact,
    required this.selected,
    required this.dense,
    required this.onTap,
  });

  final SessionPreview session;
  final bool compact;
  final bool dense;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final agentName = session.agent.toLowerCase();
    final isOmp = agentName.contains('omp') || agentName.contains('oh my pi');
    final style = isOmp
        ? const SessionSeatStyle.brick()
        : const SessionSeatStyle.oatmeal();
    final skin = isOmp ? 'blue' : 'olive';

    return Semantics(
      button: true,
      label: '${session.name}，${session.agent}',
      child: GestureDetector(
        key: Key('student-${session.id}'),
        behavior: HitTestBehavior.translucent,
        onTap: onTap,
        child: Align(
          alignment: Alignment.centerRight,
          child: AnimatedScale(
            key: Key(
              selected ? 'selected-${session.id}' : 'unselected-${session.id}',
            ),
            scale: selected ? 1.04 : 1,
            duration: const Duration(milliseconds: 140),
            child: SizedBox(
              width: compact ? 92 : (dense ? 154 : 174),
              child: SessionSeat(
                pose: switch (session.state) {
                  SessionVisualState.idle => SessionSeatPose.idle,
                  SessionVisualState.working => SessionSeatPose.working,
                  SessionVisualState.waiting => SessionSeatPose.waitingUser,
                  SessionVisualState.completed => SessionSeatPose.completed,
                  SessionVisualState.failed ||
                  SessionVisualState.stopped => SessionSeatPose.failed,
                },
                skin: skin,
                label: session.agent,
                style: style,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _GlowEdge extends StatelessWidget {
  const _GlowEdge({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return _InteractiveRegion(
      child: GestureDetector(
        key: const Key('glow-edge'),
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: Container(
          width: 12,
          decoration: const BoxDecoration(
            gradient: LinearGradient(
              colors: [Color(0x005A4BC7), Color(0xFF8B7CFF)],
            ),
            boxShadow: [
              BoxShadow(
                color: Color(0xAA8B7CFF),
                blurRadius: 16,
                spreadRadius: 3,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _InteractiveRegion extends StatelessWidget {
  const _InteractiveRegion({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return MouseRegion(child: child);
  }
}
