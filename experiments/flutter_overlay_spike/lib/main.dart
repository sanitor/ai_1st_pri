import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:window_manager/window_manager.dart';

const _windowSize = Size(300, 820);
const _overlayChannel = MethodChannel('ai1st/overlay');

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await windowManager.ensureInitialized();

  const options = WindowOptions(
    size: _windowSize,
    minimumSize: _windowSize,
    maximumSize: _windowSize,
    alwaysOnTop: true,
    backgroundColor: Colors.transparent,
    skipTaskbar: true,
    title: 'AI 一小 Overlay Spike',
    titleBarStyle: TitleBarStyle.hidden,
    windowButtonVisibility: false,
  );

  windowManager.waitUntilReadyToShow(options, () async {
    await windowManager.setAlignment(Alignment.centerRight);
    await windowManager.setResizable(false);
    await windowManager.setPreventClose(true);
    await windowManager.show(inactive: true);
  });

  runApp(const OverlayApp());
}

enum OverlayMode { expanded, compact }

class SessionPreview {
  const SessionPreview({
    required this.id,
    required this.name,
    required this.agent,
    required this.attention,
  });

  final String id;
  final String name;
  final String agent;
  final bool attention;

  SessionPreview withAttention(bool value) =>
      SessionPreview(id: id, name: name, agent: agent, attention: value);
}

const _sessionNames = [
  '小派',
  '阿码',
  '克劳德',
  '小欧',
  '可可',
  '阿拓',
  '米粒',
  '小栈',
  '补丁',
  '像素',
  '小端',
  '阿库',
  '小布',
  '码仔',
  '派派',
];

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
  });

  final OverlayMode initialMode;
  final int initialAttentionCount;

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
      ),
    );
  }
}

class OverlaySurface extends StatefulWidget {
  const OverlaySurface({
    super.key,
    required this.initialMode,
    required this.initialAttentionCount,
  });

  final OverlayMode initialMode;
  final int initialAttentionCount;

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
  }

  void _setMode(OverlayMode mode) {
    setState(() => _mode = mode);
  }

  void _setAttentionCount(int count) {
    setState(() => _attentionCount = count.clamp(0, _sessionNames.length));
  }

  void _publishInteractiveRegions(BuildContext context, int visibleCount) {
    final size = MediaQuery.sizeOf(context);
    final devicePixelRatio = MediaQuery.devicePixelRatioOf(context);
    final compact = _mode == OverlayMode.compact;
    final columnWidth = compact ? 118.0 : 250.0;
    final contentTop = 118.0;
    final contentHeight = math.max(0, size.height - contentTop - 12);
    final itemHeight = visibleCount == 0
        ? 0.0
        : compact
        ? 62.0
        : math.min(96.0, contentHeight / visibleCount);
    final preferredStep = itemHeight + (compact ? 10 : 8);
    final availableStep = visibleCount <= 1
        ? 0.0
        : math.max(0, contentHeight - itemHeight) / (visibleCount - 1);
    final step = math.min(preferredStep, availableStep);
    final regions = <Map<String, int>>[
      _region(12, 12, size.width - 30, 100, devicePixelRatio),
      _region(size.width - 14, 0, 14, size.height, devicePixelRatio),
    ];
    for (var index = 0; index < visibleCount; index++) {
      regions.add(
        _region(
          size.width - 16 - columnWidth,
          contentTop + index * step,
          columnWidth,
          itemHeight,
          devicePixelRatio,
        ),
      );
    }
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      unawaited(_sendInteractiveRegions(regions));
    });
  }

  Map<String, int> _region(
    double x,
    double y,
    double width,
    double height,
    double devicePixelRatio,
  ) {
    return {
      'x': (x * devicePixelRatio).round(),
      'y': (y * devicePixelRatio).round(),
      'width': (width * devicePixelRatio).round(),
      'height': (height * devicePixelRatio).round(),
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
    final sessions = _fakeSessions(_attentionCount);
    final visibleSessions = _mode == OverlayMode.expanded
        ? sessions
        : sessions.where((session) => session.attention).toList();
    _publishInteractiveRegions(context, visibleSessions.length);

    return ColoredBox(
      color: Colors.transparent,
      child: Stack(
        children: [
          Positioned.fill(
            right: 0,
            child: Align(
              alignment: Alignment.centerRight,
              child: _GlowEdge(onTap: () => _setMode(OverlayMode.expanded)),
            ),
          ),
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
            top: 118,
            right: 16,
            bottom: 12,
            width: _mode == OverlayMode.expanded ? 250 : 118,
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
        final itemHeight = compact
            ? 62.0
            : math.min(96.0, constraints.maxHeight / sessions.length);
        final dense = !compact && itemHeight < 74;
        final preferredStep = itemHeight + (compact ? 10 : 8);
        final availableStep = sessions.length == 1
            ? 0.0
            : math.max(0, constraints.maxHeight - itemHeight) /
                  (sessions.length - 1);
        final step = math.min(preferredStep, availableStep);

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
    return Semantics(
      button: true,
      label: '${session.name}，${session.agent}',
      child: GestureDetector(
        key: Key('student-${session.id}'),
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 140),
          padding: EdgeInsets.symmetric(
            horizontal: compact ? 6 : 10,
            vertical: 4,
          ),
          decoration: BoxDecoration(
            color: selected ? const Color(0xF2493F86) : const Color(0xD52C2850),
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
              color: session.attention
                  ? const Color(0xFFFFD85B)
                  : const Color(0x805B52A8),
              width: session.attention ? 2 : 1,
            ),
            boxShadow: session.attention
                ? const [
                    BoxShadow(
                      color: Color(0x88FFD85B),
                      blurRadius: 12,
                      spreadRadius: 1,
                    ),
                  ]
                : null,
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.end,
            children: [
              if (!compact)
                Expanded(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Text(
                        session.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: dense ? 11 : null,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      if (!dense)
                        Text(
                          session.attention ? '等待你的决定' : '正在工作',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: Theme.of(context).textTheme.labelSmall,
                        ),
                    ],
                  ),
                ),
              if (!compact) const SizedBox(width: 8),
              _StudentPlaceholder(attention: session.attention),
            ],
          ),
        ),
      ),
    );
  }
}

class _StudentPlaceholder extends StatelessWidget {
  const _StudentPlaceholder({required this.attention});

  final bool attention;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 50,
      child: Stack(
        clipBehavior: Clip.none,
        alignment: Alignment.center,
        children: [
          const Positioned(
            bottom: 0,
            child: DecoratedBox(
              decoration: BoxDecoration(
                color: Color(0xFF4E91D8),
                borderRadius: BorderRadius.vertical(top: Radius.circular(14)),
              ),
              child: SizedBox(width: 38, height: 27),
            ),
          ),
          const Positioned(
            top: 3,
            child: CircleAvatar(
              radius: 17,
              backgroundColor: Color(0xFFFFD1A8),
              child: Icon(Icons.sentiment_satisfied_alt, size: 22),
            ),
          ),
          if (attention)
            const Positioned(
              right: -1,
              top: -6,
              child: Icon(
                Icons.pan_tool_alt,
                color: Color(0xFFFFD85B),
                size: 24,
              ),
            ),
        ],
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
