import 'wardrobe.dart';
import 'appearance_panel.dart';
import 'dart:async';
import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart' show listEquals;
import 'package:flutter/services.dart';
import 'package:window_manager/window_manager.dart';
import 'orca_adapter.dart';
import 'doll.dart';
import 'seat_summary.dart';
import 'workspace_bubble.dart';
import 'zoom_panel.dart';
import 'classroom_settings.dart';
import 'package:shared_preferences/shared_preferences.dart';

typedef _HitRegion = ({int x, int y, int width, int height});
typedef Seat = OrcaSessionSnapshot;

extension SeatState on Seat {
  String get status => !linked
      ? '未连接'
      : switch (action) {
          'waiting_user' => '等待确认',
          'working' => '工作中',
          'completed' => '已完成 · 未读',
          'idle' => '已完成 · 已读',
          'failed' => '已中断',
          _ => '空闲',
        };
  bool get linked => terminalHandle != null;
  String get action => !linked
      ? 'idle'
      : agent.interrupted
      ? 'failed'
      : switch (agent.state) {
          OrcaAgentState.blocked || OrcaAgentState.waiting => 'waiting_user',
          OrcaAgentState.working => 'working',
          OrcaAgentState.done => worktree.unread ? 'completed' : 'idle',
        };
  bool get attention =>
      action == 'waiting_user' ||
      action == 'failed' ||
      (action == 'completed' && worktree.unread);
  int get priority => attention
      ? 0
      : action == 'working'
      ? 1
      : linked
      ? 2
      : 3;
}

// Orca can reorder results when a workspace becomes active.
List<Seat> stableSeats(List<Seat> previous, List<Seat> incoming) {
  final byProject = <String, Map<String, Seat>>{
    for (final seat in previous) seat.worktree.projectId: {},
  };
  final current = {for (final seat in incoming) seat.id: seat};
  for (final old in previous) {
    final fresh = current.remove(old.id);
    if (fresh != null) {
      (byProject[fresh.worktree.projectId] ??= {})[fresh.id] = fresh;
    }
  }
  for (final fresh in current.values) {
    (byProject[fresh.worktree.projectId] ??= {})[fresh.id] = fresh;
  }
  return [for (final group in byProject.values) ...group.values];
}

List<List<Seat>> projectRows(List<Seat> sessions, bool compact) {
  final groups = <String, List<Seat>>{};
  for (final s in sessions) {
    (groups[s.worktree.projectId] ??= []).add(s);
  }
  return [
    for (final group in groups.values)
      if (!compact || group.any((s) => s.attention)) group,
  ];
}

class DesktopClassroom extends StatefulWidget {
  const DesktopClassroom({
    super.key,
    required this.rig,
    required this.adapter,
    this.revealOrca,
    this.settings = const ClassroomSettings(),
    this.preferences,
  });
  final ClassroomSettings settings;
  final SharedPreferencesAsync? preferences;
  final DollRig rig;
  final OrcaAdapter adapter;
  final Future<void> Function()? revealOrca;
  @override
  State<DesktopClassroom> createState() => _DesktopClassroomState();
}

class _DesktopClassroomState extends State<DesktopClassroom> {
  List<Seat> sessions = [];
  ({String project, String anchor})? expanded;
  int page = 0, offset = 0;
  late bool showSummary = widget.settings.showSummary;
  int pollGeneration = 0;
  late bool compact = widget.settings.compact;
  String? connectionError;
  bool get offline => connectionError != null;
  bool opening = false;
  Timer? timer;
  String? error;
  Timer? errorTimer;
  double? settingsTop;
  String? editing;
  final random = math.Random();
  late Wardrobe wardrobe = widget.settings.wardrobe;
  Future<void> pendingSave = Future.value();

  void edit(Seat seat, double top) => setState(() {
    editing = seat.id;
    settingsTop = top;
    expanded = null;
    hovered = null;
  });

  void changeStyle(Wardrobe value) {
    setState(() => wardrobe = value);
    final prefs = widget.preferences;
    if (prefs == null) return;
    pendingSave = pendingSave
        .then((_) => prefs.setString(Wardrobe.key, value.encode()))
        .catchError((Object _) {
          if (mounted) notifyError('外观保存失败');
        });
  }

  late double zoom = widget.settings.zoom.clamp(
    ZoomPanel.minimum,
    ZoomPanel.maximum,
  );

  void notifyError(String text) {
    errorTimer?.cancel();
    setState(() => error = text);
    errorTimer = Timer(const Duration(seconds: 3), () {
      if (mounted) setState(() => error = null);
    });
  }

  void setZoom(double value) {
    if (zoom == value) return;
    setState(() {
      zoom = value;
      page = offset = 0;
      expanded = null;
      hovered = null;
    });
    unawaited(widget.preferences?.setDouble(ClassroomSettings.zoomKey, value));
  }

  void setCompact(bool value) {
    setState(() {
      compact = value;
      expanded = null;
      page = offset = 0;
      error = null;
    });
    unawaited(widget.preferences?.setBool(ClassroomSettings.compactKey, value));
  }

  String? hovered;
  static const channel = MethodChannel('ai1st/overlay');
  final masks = <String, (BuildContext, List<Rect>)>{};
  List<_HitRegion> controls = [];
  List<_HitRegion>? lastRegions;
  bool scheduled = false;

  // Measure after layout to include the current fan-out animation transform.
  void publish() {
    if (scheduled) return;
    scheduled = true;
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      scheduled = false;
      if (!mounted) return;
      final regions = [...controls];
      final root = context.findRenderObject();
      for (final (seat, mask) in masks.values) {
        if (!seat.mounted) continue;
        final box = seat.findRenderObject() as RenderBox;
        final origin = box.localToGlobal(Offset.zero, ancestor: root);
        for (final rect in mask) {
          final x = (origin.dx + rect.left * box.size.width).round();
          final y = (origin.dy + rect.top * box.size.height).round();
          regions.add((
            x: x,
            y: y,
            width: (origin.dx + rect.right * box.size.width).round() - x,
            height: (origin.dy + rect.bottom * box.size.height).round() - y,
          ));
        }
      }
      if (listEquals(lastRegions, regions)) return;
      lastRegions = regions;
      try {
        await channel.invokeMethod('setInteractiveRegions', [
          for (final r in regions)
            {'x': r.x, 'y': r.y, 'width': r.width, 'height': r.height},
        ]);
      } on MissingPluginException {
        // No native overlay in widget tests.
      } on PlatformException {
        // A later frame may already have published a newer layout.
        if (identical(lastRegions, regions)) lastRegions = null;
      }
    });
  }

  void hover(String? id) {
    if (mounted && hovered != id) setState(() => hovered = id);
  }

  Widget watch(String id, Widget child) => MouseRegion(
    hitTestBehavior: HitTestBehavior.deferToChild,
    cursor: SystemMouseCursors.click,
    onEnter: (_) => hover(id),
    onExit: (_) {
      if (hovered == id) hover(null);
    },
    child: child,
  );

  @override
  void initState() {
    super.initState();
    channel.setMethodCallHandler((call) async {
      if (call.method == 'pointerOutside') hover(null);
      if (call.method == 'systemSleep' || call.method == 'systemWake') {
        timer?.cancel();
        pollGeneration++;
        lastRegions = null;
        setState(() {
          hovered = null;
          connectionError = '正在重新连接 Orca';
        });
        if (call.method == 'systemWake') unawaited(poll());
      }
    });
    poll();
  }

  Future<void> poll() async {
    final generation = pollGeneration;
    try {
      final snap = await widget.adapter.loadSnapshot();
      if (!mounted || generation != pollGeneration) return;
      final initialized = wardrobe.initialize(snap.sessions, random);
      if (!identical(initialized, wardrobe)) changeStyle(initialized);
      setState(() {
        sessions = stableSeats(sessions, snap.sessions);
        connectionError = null;
        if (editing != null && !sessions.any((s) => s.id == editing)) {
          editing = null;
        }
        final selected = expanded;
        if (selected != null &&
            !projectRows(sessions, compact).any(
              (row) =>
                  row.length > 1 &&
                  row.first.worktree.projectId == selected.project &&
                  row.any((s) => s.id == selected.anchor),
            )) {
          expanded = null;
        }
      });
    } catch (failure) {
      if (mounted && generation == pollGeneration) {
        setState(
          () => connectionError = switch (failure) {
            OrcaCliMissing() => '请安装 Orca 或启用 CLI',
            FormatException() => 'Orca 数据不兼容，请检查版本',
            _ => '请启动 Orca · 正在重连',
          },
        );
      }
    }
    if (mounted && generation == pollGeneration) {
      timer = Timer(Duration(milliseconds: offline ? 5000 : 2500), poll);
    }
  }

  @override
  void dispose() {
    channel.setMethodCallHandler(null);
    errorTimer?.cancel();
    timer?.cancel();
    super.dispose();
  }

  Future<void> focus(Seat seat) async {
    if (offline || opening) return;
    if (!seat.linked) {
      notifyError('终端未连接');
      return;
    }
    opening = true;
    try {
      final selection = expanded;
      await widget.adapter.focusSession(seat);
      if (!mounted) return;
      if (widget.revealOrca != null) {
        try {
          await widget.revealOrca!();
        } catch (_) {
          if (mounted) notifyError('未能唤起 Orca');
          return;
        }
      }
      if (mounted && selection == expanded) {
        setState(() {
          expanded = null;
          error = null;
        });
      }
    } catch (_) {
      if (mounted) notifyError('无法定位终端');
    } finally {
      opening = false;
    }
  }

  void toggle(String id, Seat lead) => setState(() {
    settingsTop = null;
    expanded = expanded?.project == id ? null : (project: id, anchor: lead.id);
    offset = 0;
    error = null;
  });
  Widget pill(
    String text,
    VoidCallback tap, {
    bool active = false,
    String? subtitle,
  }) => GestureDetector(
    onTap: tap,
    child: Container(
      alignment: Alignment.center,
      padding: const EdgeInsets.symmetric(horizontal: 9),
      decoration: BoxDecoration(
        color: active ? const Color(0xffffdf97) : const Color(0xfffff5dc),
        border: Border.all(color: const Color(0xff754f34), width: 1.6),
        borderRadius: BorderRadius.circular(11),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(text, maxLines: 1, overflow: TextOverflow.ellipsis),
          if (subtitle != null)
            Text(
              subtitle,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontSize: 10, color: Color(0xff805f42)),
            ),
        ],
      ),
    ),
  );

  @override
  Widget build(BuildContext context) => MaterialApp(
    debugShowCheckedModeBanner: false,
    home: Material(
      color: Colors.transparent,
      textStyle: const TextStyle(
        fontSize: 12,
        fontWeight: FontWeight.w600,
        color: Color(0xff523622),
      ),
      child: LayoutBuilder(
        builder: (context, box) {
          final groups = projectRows(sessions, compact);
          final height = box.maxHeight, width = box.maxWidth;
          const headerHeight = 38.0;
          final step = 149.0 * zoom;
          final w = step * .80;
          final seatHeight = w * 1.5;
          final capacity = math.max(
            1,
            ((height - headerHeight - seatHeight) / step).floor() + 1,
          );
          final pages = math.max(1, (groups.length / capacity).ceil());
          final current = math.min(page, pages - 1);
          final rows = groups.skip(current * capacity).take(capacity).toList();
          final stackHeight = rows.isEmpty
              ? 30.0
              : headerHeight + seatHeight + (rows.length - 1) * step;
          final headerTop = math.max(0.0, (height - stackHeight) / 2);
          // The final three columns of the 36-column seat mask are transparent.
          final edge = -w * 3 / 36;
          // Reserve space for the task summary without changing seat size on hover.
          final margin = (width - 480).clamp(160.0, 330.0);
          final slots = math.max(1, ((width - margin) / w).floor());
          masks.clear();
          controls = [];
          final regions = controls;
          final children = <Widget>[];
          void place(
            double right,
            double top,
            double dx,
            double dy,
            Widget child, {
            Key? key,
            bool hit = true,
          }) {
            if (hit) {
              regions.add((
                x: (width - right - dx).round(),
                y: top.round(),
                width: dx.round(),
                height: dy.round(),
              ));
            }
            children.add(
              Positioned(
                key: key,
                right: right,
                top: top,
                width: dx,
                height: dy,
                child: child,
              ),
            );
          }

          place(
            36,
            headerTop,
            32,
            30,
            Tooltip(
              message: '设置',
              child: GestureDetector(
                onTap: () => setState(() {
                  settingsTop = settingsTop == null ? headerTop : null;
                  editing = null;
                  expanded = null;
                }),
                child: Container(
                  decoration: BoxDecoration(
                    color: settingsTop != null
                        ? const Color(0xffffdf97)
                        : const Color(0xfffff5dc),
                    border: Border.all(
                      color: const Color(0xff754f34),
                      width: 1.6,
                    ),
                    borderRadius: BorderRadius.circular(11),
                  ),
                  child: const Icon(
                    Icons.settings_outlined,
                    size: 18,
                    color: Color(0xff523622),
                  ),
                ),
              ),
            ),
          );
          place(0, headerTop, 32, 30, pill('×', () => windowManager.close()));
          if (pages > 1) {
            place(
              72,
              headerTop,
              65,
              30,
              pill(
                '${current + 1}/$pages ›',
                () => setState(() {
                  page = (current + 1) % pages;
                  expanded = null;
                  hovered = null;
                }),
                active:
                    !offline &&
                    groups.any(
                      (g) => !rows.contains(g) && g.any((s) => s.attention),
                    ),
              ),
            );
          }
          for (final (i, group) in rows.indexed) {
            final project = group.first.worktree.projectName;
            final id = group.first.worktree.projectId;
            final open = expanded?.project == id && group.length > 1;
            final lead = group.reduce(
              (a, b) => a.priority <= b.priority ? a : b,
            );
            // Keep the rightmost student and nameplate in place while paging.
            final pinned = open && slots > 1;
            final anchor = open
                ? group.firstWhere((s) => s.id == expanded!.anchor)
                : lead;
            final members = open
                ? [
                    if (!pinned) anchor,
                    ...group.where((s) => s.id != anchor.id),
                  ]
                : [lead];
            final perPage = pinned ? slots - 1 : slots;
            final groupPages = (members.length / perPage).ceil();
            final groupPage = open
                ? math.min(offset ~/ perPage, groupPages - 1)
                : 0;
            final visible = [
              if (pinned) anchor,
              ...members.skip(groupPage * perPage).take(perPage),
            ];
            final top = headerTop + headerHeight + i * step;
            final right = edge + w * visible.length;
            final target = visible.where((s) => s.id == hovered).firstOrNull;
            if (target != null && settingsTop == null) {
              final bubbleHeight = showSummary ? 136.0 : 76.0;
              final provider = target.agent.agentType ?? 'Agent';
              final detail =
                  '$provider · ${group.indexOf(target) + 1} · ${offline ? "离线" : target.status}';
              place(
                right,
                (top + step * .5 - bubbleHeight / 2).clamp(
                  0.0,
                  math.max(0.0, height - bubbleHeight),
                ),
                math.min(width - right - 4, 326.0),
                bubbleHeight,
                IgnorePointer(
                  child: WorkspaceBubble(
                    project: project,
                    workspace: target.worktree.displayName,
                    count: group.length,
                    attention: !offline && target.attention,
                    attentionCount: offline
                        ? 0
                        : group.where((s) => s.attention).length,
                    detail: detail,
                    summary: showSummary ? seatSummary(target.agent) : null,
                  ),
                ),
                hit: false,
              );
            }
            if (open) {
              final controlRight = edge + w * math.min(slots, group.length);
              final controlTop = math.min(height - 25, top + step * .5 + 69);
              place(
                controlRight,
                controlTop,
                58,
                24,
                pill('收起', () => toggle(id, lead)),
              );
              if (groupPages > 1) {
                place(
                  controlRight + 60,
                  controlTop,
                  90,
                  24,
                  pill(
                    '下一组 ${groupPage + 1}/$groupPages',
                    () => setState(() {
                      offset = ((groupPage + 1) % groupPages) * perPage;
                      hovered = null;
                    }),
                    active:
                        !offline &&
                        members.any((s) => s.attention && !visible.contains(s)),
                  ),
                );
              }
            }
            for (final (j, s) in visible.indexed) {
              final choose = group.length > 1 && !open;

              place(
                edge + j * w,
                top,
                w,
                seatHeight,
                TweenAnimationBuilder<double>(
                  tween: Tween(begin: open ? j * w : 0.0, end: 0.0),
                  duration: const Duration(milliseconds: 220),
                  curve: Curves.easeOutCubic,
                  builder: (context, x, child) {
                    publish();
                    return Transform.translate(
                      offset: Offset(x, 0),
                      child: child,
                    );
                  },
                  child: watch(
                    s.id,
                    GestureDetector(
                      onTap: () => choose ? toggle(id, lead) : focus(s),
                      onSecondaryTap: () => edit(s, top),
                      child: Stack(
                        fit: StackFit.expand,
                        children: [
                          Opacity(
                            opacity: s.linked && !offline ? 1 : .48,
                            child: Doll(
                              rig: widget.rig,
                              action: s.action,
                              outfit: wardrobe.outfit(s),
                              onMask: (ctx, mask) {
                                masks[s.id] = (ctx, mask);
                                publish();
                              },
                            ),
                          ),
                          if (j == 0)
                            Positioned(
                              top: w * 1.095,
                              left: w * .128,
                              width: w * .744,
                              height: w * .15,
                              child: ProjectPlate(
                                name: project,
                                active: !offline && lead.attention,
                                onTap: () => group.length > 1
                                    ? toggle(id, lead)
                                    : focus(s),
                              ),
                            ),
                        ],
                      ),
                    ),
                  ),
                ),
                hit: false,
                key: ValueKey(s.id),
              );
            }
          }
          final selected = editing == null
              ? null
              : sessions.where((s) => s.id == editing).firstOrNull;
          if (settingsTop != null && selected != null) {
            final panelHeight = math.min(432.0, height - 8);
            place(
              205,
              settingsTop!.clamp(4.0, height - panelHeight - 4),
              math.min(width - 209, 424.0),
              panelHeight,
              AppearancePanel(
                rig: widget.rig,
                groups: projectRows(sessions, false),
                seat: selected,
                wardrobe: wardrobe,
                onSeat: (s) => edit(s, settingsTop!),
                onChange: changeStyle,
                onBack: () => setState(() => editing = null),
                onClose: () => setState(() {
                  editing = null;
                  settingsTop = null;
                }),
              ),
              key: const ValueKey('appearance-panel'),
            );
          } else if (settingsTop != null) {
            // Keep the slider stationary as the centered column changes height.
            place(
              250,
              math.min(settingsTop!, height - 232),
              238,
              230,
              ZoomPanel(
                showSummary: showSummary,
                onSummaryChanged: (value) {
                  setState(() => showSummary = value);
                  unawaited(
                    widget.preferences?.setBool(
                      ClassroomSettings.summaryKey,
                      value,
                    ),
                  );
                },
                onAppearance: sessions.isEmpty
                    ? null
                    : () => edit(sessions.first, settingsTop!),
                compact: compact,
                onCompactChanged: setCompact,
                zoom: zoom,
                onChanged: setZoom,
                onClose: () => setState(() => settingsTop = null),
              ),
              key: const ValueKey("zoom-panel"),
            );
          }
          if (error != null || (offline && settingsTop == null)) {
            place(
              pages > 1 ? 142 : 72,
              headerTop,
              220,
              30,
              IgnorePointer(
                child: pill(error ?? connectionError!, () {}, active: true),
              ),
              hit: false,
            );
          }
          publish();
          return Stack(children: children);
        },
      ),
    ),
  );
}
