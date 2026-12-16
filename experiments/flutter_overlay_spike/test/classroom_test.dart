import 'package:ai_1st_school_overlay/classroom.dart';
import 'package:ai_1st_school_overlay/doll.dart';
import 'package:ai_1st_school_overlay/orca_adapter.dart';
import 'package:ai_1st_school_overlay/workspace_bubble.dart';
import 'package:flutter/material.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

Seat seat(
  String workspace,
  int n,
  String state, {
  String? project,
  String? repoId,
}) => Seat(
  worktree: OrcaWorktreeSnapshot(
    worktreeId: workspace,
    displayName: project == null ? 'main' : workspace,
    repo: project ?? workspace,
    repoId: repoId,
    status: 'working',
    unread: false,
    agents: [],
  ),
  agent: OrcaAgentSnapshot.fromJson({
    'paneKey': 'tab:$n',
    'state': state,
    'agentType': n == 1 ? 'codex' : 'omp',
    'updatedAt': 1,
    'stateStartedAt': 1,
  }),
  terminalHandle: 'term$n',
);

class MockOrca extends OrcaAdapter {
  String? focused;
  bool fail = false;
  List<Seat>? rows;
  @override
  Future<OrcaSnapshot> loadSnapshot() async => OrcaSnapshot(
    sessions:
        rows ??
        [
          seat('A', 1, 'working'),
          seat('A', 2, 'waiting'),
          seat('A', 3, 'done'),
          seat('B', 4, 'working'),
        ],
  );
  @override
  Future<void> focusSession(Seat s) async {
    if (fail) throw const OrcaAdapterException('failed');
    focused = s.terminalHandle;
  }
}

void main() {
  testWidgets(
    'one plate per project across workspaces, hover details and focus exact member',
    (t) async {
      final rig = (await t.runAsync(DollRig.load))!;
      addTearDown(rig.image.dispose);
      final adapter = MockOrca()
        ..rows = [
          seat('feature', 1, 'working', project: 'Garden', repoId: 'a'),
          seat('main', 2, 'waiting', project: 'Garden', repoId: 'a'),
          seat('other', 3, 'working', project: 'Garden', repoId: 'b'),
        ];
      await t.binding.setSurfaceSize(const Size(640, 800));
      addTearDown(() => t.binding.setSurfaceSize(null));
      await t.pumpWidget(DesktopClassroom(rig: rig, adapter: adapter));
      await t.pump();
      expect(find.text('全部 · 2'), findsOneWidget);
      expect(find.text('Garden'), findsNWidgets(2));
      expect(find.byType(WorkspaceBubble), findsNothing);
      expect(find.text('main'), findsNothing);
      await t.tap(find.text('全部 · 2'));
      await t.pump();
      expect(find.text('关注 · 1'), findsOneWidget);
      final plate = find.byType(ProjectPlate);
      expect(plate, findsOneWidget);
      await t.tap(plate);
      await t.pump();
      await t.pump(const Duration(milliseconds: 250));
      expect(adapter.focused, isNull);
      expect(find.byType(Doll), findsNWidgets(2));
      expect(plate, findsOneWidget);
      final mouse = await t.createGesture(kind: PointerDeviceKind.mouse);
      await mouse.addPointer(location: const Offset(1, 1));
      await mouse.moveTo(t.getCenter(plate));
      await t.pump();
      expect(find.text('main'), findsOneWidget);
      final other = find.byKey(const ValueKey('feature:tab:1'));
      await mouse.moveTo(t.getCenter(other));
      await t.pump();
      expect(find.text('feature'), findsOneWidget);
      expect(find.text('main'), findsNothing);
      await mouse.moveTo(const Offset(1, 1));
      await t.pump();
      expect(find.byType(WorkspaceBubble), findsNothing);
      await t.tap(other);
      await t.pump();
      expect(adapter.focused, 'term1');
      await mouse.removePointer();
      await t.pumpWidget(const SizedBox.shrink());
    },
  );

  testWidgets(
    'all five actions transition from every pose including interrupted gestures',
    (t) async {
      final rig = (await t.runAsync(DollRig.load))!;
      addTearDown(rig.image.dispose);
      final actions = (rig.data['actions'] as Map).values;
      final poses = {...rig.branches.expand((b) => b), 'left', 'right'};
      for (final pose in poses) {
        for (final action in actions) {
          final route = rig.transition(pose, action.first[0]);
          expect(route.every(poses.contains), isTrue);
        }
      }
      expect(rig.transition('up', 'left'), [
        'raise',
        'free',
        'put',
        'lowerPen',
        'look',
      ]);
      expect(rig.transition('look', 'done'), ['lowerPen', 'put', 'book']);
      expect(rig.transition('raise', 'up'), isEmpty);
    },
  );

  test('polling retains workspace and agent order with fresh status', () {
    final rows = stableSeats(
      [
        seat('A', 1, 'working'),
        seat('A', 2, 'working'),
        seat('B', 3, 'working'),
      ],
      [
        seat('C', 4, 'working'),
        seat('B', 3, 'working'),
        seat('A', 2, 'working'),
        seat('A', 1, 'done'),
      ],
    );
    expect(rows.map((s) => s.terminalHandle), [
      'term1',
      'term2',
      'term3',
      'term4',
    ]);
    expect(rows.first.action, 'completed');
  });
  testWidgets(
    'distinct same-name workspaces, expand left, focus exact seat, compact',
    (t) async {
      final rig = (await t.runAsync(DollRig.load))!;
      final adapter = MockOrca();
      await t.binding.setSurfaceSize(const Size(640, 800));
      addTearDown(() => t.binding.setSurfaceSize(null));
      await t.pumpWidget(DesktopClassroom(rig: rig, adapter: adapter));
      await t.pump();
      expect(find.byType(Doll), findsNWidgets(2));
      expect(t.widget<Doll>(find.byType(Doll).first).action, 'waiting_user');
      await t.tap(find.byType(Doll).first);
      await t.pump();
      await t.pump(const Duration(milliseconds: 250));
      expect(adapter.focused, isNull);
      expect(t.widget<Doll>(find.byType(Doll).first).action, 'waiting_user');
      expect(find.byType(Doll), findsNWidgets(4));
      final positions = find
          .byType(Doll)
          .evaluate()
          .map((e) => t.getCenter(find.byWidget(e.widget)))
          .toList();
      expect(positions[0].dx, greaterThan(positions[2].dx));
      expect(positions[0].dy, positions[2].dy);
      expect(positions[0].dx, positions[3].dx);
      await t.tap(find.byType(Doll).at(2));
      await t.pump();
      expect(adapter.focused, 'term3');
      await t.tap(find.text('全部 · 2'));
      await t.pump();
      expect(find.byType(Doll), findsOneWidget);
      await t.pumpWidget(const SizedBox.shrink());
      rig.image.dispose();
    },
  );

  testWidgets(
    'anchor stays at right after state changes, all pages selectable, failure keeps row open',
    (t) async {
      final rig = (await t.runAsync(DollRig.load))!;
      final adapter = MockOrca()
        ..rows = [
          for (int i = 1; i <= 6; i++)
            seat('A', i, i == 5 ? 'waiting' : 'working'),
        ];
      await t.binding.setSurfaceSize(const Size(640, 800));
      addTearDown(() => t.binding.setSurfaceSize(null));
      await t.pumpWidget(DesktopClassroom(rig: rig, adapter: adapter));
      await t.pump();
      Finder student(int i) => find.byKey(ValueKey('A:tab:$i'));
      final original = t.getCenter(student(5));
      await t.tap(student(5));
      await t.pump();
      await t.pump(const Duration(milliseconds: 250));
      expect(t.getCenter(student(5)), original);
      for (final i in [1, 2, 3, 5]) {
        expect(student(i), findsOneWidget);
      }
      adapter.rows = [
        for (int i = 6; i >= 1; i--)
          seat('A', i, i == 1 ? 'waiting' : 'working'),
      ];
      await t.pump(const Duration(seconds: 3));
      await t.pump();
      expect(t.getCenter(student(5)), original);
      await t.tap(find.textContaining('下一组'));
      await t.pump();
      await t.pump(const Duration(milliseconds: 250));
      expect(student(4), findsOneWidget);
      expect(student(6), findsOneWidget);
      adapter.fail = true;
      await t.tap(student(6));
      await t.pump();
      expect(find.text('无法定位终端'), findsOneWidget);
      expect(student(6), findsOneWidget);
      adapter.fail = false;
      await t.tap(student(6));
      await t.pump();
      expect(adapter.focused, 'term6');
      expect(student(1), findsOneWidget);
      expect(find.byType(Doll), findsOneWidget);
      await t.pumpWidget(const SizedBox.shrink());
      rig.image.dispose();
    },
  );

  testWidgets(
    'hover follows each seat and native regions exclude transparent margins',
    (t) async {
      final rig = (await t.runAsync(DollRig.load))!;
      addTearDown(rig.image.dispose);
      await t.binding.setSurfaceSize(const Size(640, 800));
      addTearDown(() => t.binding.setSurfaceSize(null));
      const channel = MethodChannel('ai1st/overlay');
      final messenger = t.binding.defaultBinaryMessenger;
      List<Rect> published = [];
      messenger.setMockMethodCallHandler(channel, (call) async {
        published = [
          for (final r in call.arguments as List)
            Rect.fromLTWH(
              r['x'].toDouble(),
              r['y'].toDouble(),
              r['width'].toDouble(),
              r['height'].toDouble(),
            ),
        ];
        return published.length;
      });
      addTearDown(() => messenger.setMockMethodCallHandler(channel, null));
      bool hits(Offset point) => published.any((r) => r.contains(point));
      final adapter = MockOrca();
      await t.pumpWidget(DesktopClassroom(rig: rig, adapter: adapter));
      await t.pump();
      final rect = t.getRect(find.byType(Doll).first);
      final corner = rect.topLeft + const Offset(2, 2);
      expect(hits(corner), isFalse);
      expect(hits(rect.topCenter + const Offset(0, 28)), isTrue);
      expect(hits(rect.center + const Offset(0, 33)), isTrue);
      final hand = rect.topLeft + const Offset(9, 39);
      expect(hits(hand), isTrue);
      final mouse = await t.createGesture(kind: PointerDeviceKind.mouse);
      await mouse.addPointer(location: corner);
      await t.pump();
      expect(find.textContaining('等待确认'), findsNothing);
      await mouse.moveTo(hand);
      await t.pump();
      expect(find.text('omp · 2 · 等待确认'), findsOneWidget);
      expect(adapter.focused, isNull);
      await mouse.moveTo(corner);
      await t.pump();
      expect(find.textContaining('等待确认'), findsNothing);
      await t.tapAt(corner);
      await t.pump();
      expect(find.byType(Doll), findsNWidgets(2));
      await t.tapAt(hand);
      await t.pump();
      await t.pump(const Duration(milliseconds: 250));
      final left = t.getCenter(find.byType(Doll).at(2));
      expect(hits(left), isTrue);
      await mouse.moveTo(left);
      await t.pump();
      expect(find.text('omp · 3 · 已完成'), findsOneWidget);
      await mouse.moveTo(const Offset(2, 2));
      await t.pump();
      await t.tap(find.text('A'));
      await t.pump();
      expect(hits(left), isFalse);
      adapter.rows = [for (int i = 0; i < 7; i++) seat('row$i', i, 'working')];
      await t.pump(const Duration(seconds: 3));
      await t.pump();
      final last = t.getCenter(find.byType(Doll).last);
      expect(hits(last), isTrue);
      await t.tap(find.text('1/2 ›'));
      await t.pump();
      expect(find.byType(Doll), findsOneWidget);
      expect(hits(last), isFalse);
      expect(hits(t.getCenter(find.byType(Doll))), isTrue);
      await mouse.removePointer();
      await t.pumpWidget(const SizedBox.shrink());
    },
  );
}
