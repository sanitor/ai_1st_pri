import 'dart:async';
import 'dart:convert';
import 'dart:math';
import 'package:ai_1st_school_overlay/classroom.dart';
import 'package:ai_1st_school_overlay/doll.dart';
import 'package:ai_1st_school_overlay/seat_summary.dart';
import 'package:ai_1st_school_overlay/orca_adapter.dart';
import 'package:ai_1st_school_overlay/workspace_bubble.dart';
import 'package:flutter/material.dart';
import 'package:ai_1st_school_overlay/wardrobe.dart';
import 'package:ai_1st_school_overlay/appearance_panel.dart';
import 'package:ai_1st_school_overlay/classroom_settings.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

Seat seat(
  String workspace,
  int n,
  String state, {
  String? project,
  String? repoId,
  bool unread = false,
  bool connected = true,
  String? prompt,
  String? toolName,
  String? reply,
}) => Seat(
  worktree: WorkspaceSnapshot(
    worktreeId: workspace,
    displayName: project == null ? 'main' : workspace,
    repo: project ?? workspace,
    repoId: repoId,
    status: 'working',
    unread: unread,
    agents: [],
  ),
  agent: parseOrcaAgent({
    'paneKey': 'tab:$n',
    'state': state,
    'prompt': prompt,
    'toolName': toolName,
    'lastAssistantMessage': reply,
    'agentType': n == 1 ? 'codex' : 'omp',
    'updatedAt': 1,
    'stateStartedAt': 1,
  }),
  terminalHandle: connected ? 'term$n' : null,
);

class MockOrca extends OrcaAdapter {
  String? focused;
  bool fail = false;
  Object? disconnected;
  List<Seat>? rows;
  int loads = 0;
  Future<SessionList>? delayed;
  @override
  Future<SessionList> loadSnapshot() async {
    loads++;
    if (delayed != null) return delayed!;
    if (disconnected != null) throw disconnected!;
    return SessionList(
      sessions:
          rows ??
          [
            seat('A', 1, 'working'),
            seat('A', 2, 'waiting'),
            seat('A', 3, 'done', reply: '已合并。测试通过。'),
            seat('B', 4, 'working'),
          ],
    );
  }

  @override
  Future<void> focusSession(Seat s) async {
    if (fail) throw const OrcaAdapterException('failed');
    focused = s.terminalHandle;
  }
}

class MockSource extends MockOrca {
  MockSource(this.source);
  @override
  final SessionSource source;
  bool closed = false;
  @override
  void close() {
    closed = true;
  }
}

class TestPreferences extends Fake implements SharedPreferencesAsync {
  final values = <String, Object?>{};
  final wardrobeWrites = <String>[];
  @override
  Future<Map<String, Object?>> getAll({Set<String>? allowList}) async => {
    for (final key in allowList!) key: values[key],
  };
  @override
  Future<void> setDouble(String key, double value) async {
    values[key] = value;
  }

  @override
  Future<void> setString(String key, String value) async {
    if (key == Wardrobe.key) wardrobeWrites.add(value);
    values[key] = value;
  }

  @override
  Future<void> setStringList(String key, List<String> value) async {
    values[key] = value;
  }

  @override
  Future<void> setBool(String key, bool value) async {
    values[key] = value;
  }
}

void main() {
  final binding = TestWidgetsFlutterBinding.ensureInitialized();
  setUp(() {
    binding.platformDispatcher.localesTestValue = const [Locale('zh')];
    addTearDown(binding.platformDispatcher.clearLocalesTestValue);
  });
  testWidgets(
    'single selection discards late rows, restores source and language without polling Orca',
    (t) async {
      final rig = (await t.runAsync(DollRig.load))!;
      addTearDown(rig.image.dispose);
      final prefs = TestPreferences();
      final orca = MockOrca();
      final stale = Completer<SessionList>();
      final t3 = MockSource(SessionSource.t3code)..rows = [];
      final think = MockSource(SessionSource.thinkRail)..delayed = stale.future;
      DesktopClassroom app(ClassroomSettings settings) => DesktopClassroom(
        rig: rig,
        adapter: orca,
        settings: settings,
        preferences: prefs,
        sourceFactory: (source, adapter, folders) => switch (source) {
          SessionSource.orca => adapter,
          SessionSource.thinkRail => think,
          SessionSource.t3code => t3,
        },
      );
      await t.pumpWidget(app(const ClassroomSettings()));
      await t.pump();
      Future<void> tap(String text) async {
        await t.tap(find.text(text));
        await t.pump();
        await t.pump();
      }

      await t.tap(find.byIcon(Icons.settings_outlined));
      await t.pump();
      await tap('English');
      expect(find.text('Language'), findsOneWidget);
      await tap('ThinkRail');
      expect(find.byType(Doll), findsNothing);
      await tap('T3 Code');
      expect(think.closed, true);
      stale.complete(SessionList(sessions: [seat('late', 1, 'done')]));
      await t.pump(const Duration(seconds: 8));
      expect(orca.loads, 1);
      expect(think.loads, 1);
      expect(find.byType(Doll), findsNothing);
      final saved = await ClassroomSettings.load(prefs);
      expect(saved.source, SessionSource.t3code);
      expect(saved.language, AppLanguage.en);
      await t.pumpWidget(const SizedBox.shrink());
      await t.pumpWidget(app(saved));
      await t.pump();
      expect(find.text('Select T3 folders in settings'), findsOneWidget);
      expect(orca.loads, 1);
      await t.tap(find.byIcon(Icons.settings_outlined));
      await t.pump();
      const channel = MethodChannel('ai1st/overlay');
      final messenger = t.binding.defaultBinaryMessenger;
      messenger.setMockMethodCallHandler(
        channel,
        (call) async => call.method == 'chooseProjectFolders'
            ? ['/a', '/b', r'C:\工作\My Project', r'\\server\share\project']
            : null,
      );
      addTearDown(() => messenger.setMockMethodCallHandler(channel, null));
      await tap('Choose project folders');
      expect(t3.loads, 1);
      expect((await ClassroomSettings.load(prefs)).folders, [
        '/a',
        '/b',
        r'C:\工作\My Project',
        r'\\server\share\project',
      ]);
      await tap('Orca');
      expect(t3.closed, true);
      expect(orca.loads, 2);
      await tap('Student appearance');
      for (final title in ['Eyes', 'Face', 'Clothes', 'Style']) {
        await tap(title);
      }
      await t.pumpWidget(const SizedBox.shrink());
    },
  );
  test(
    'project uniforms and personal styles stay scoped to the selected source',
    () {
      final orca = seat('same', 1, 'working');
      Seat copy(SessionSource source) =>
          Seat(worktree: orca.worktree, agent: orca.agent, source: source);
      final think = copy(SessionSource.thinkRail);
      final t3 = copy(SessionSource.t3code);
      final styles = const Wardrobe()
          .select(orca, StylePart.shirt, 1)
          .select(think, StylePart.shirt, 2)
          .select(t3, StylePart.shirt, 3)
          .select(orca, StylePart.hair, 0)
          .select(t3, StylePart.hair, 2)
          .select(think, StylePart.hair, 3);
      final saved = Wardrobe.decode(styles.encode());
      expect(
        [
          for (final s in [orca, think, t3]) saved.choice(s, StylePart.shirt),
        ],
        [1, 2, 3],
      );
      expect(
        [
          for (final s in [orca, think, t3]) saved.choice(s, StylePart.hair),
        ],
        [0, 3, 2],
      );
    },
  );
  testWidgets(
    'system language follows locale changes and falls back to English',
    (t) async {
      final rig = (await t.runAsync(DollRig.load))!;
      addTearDown(rig.image.dispose);
      final adapter = MockOrca();
      await t.pumpWidget(DesktopClassroom(rig: rig, adapter: adapter));
      await t.pump();
      expect(find.byTooltip('设置'), findsOneWidget);
      binding.platformDispatcher.localesTestValue = const [Locale('fr', 'CA')];
      await t.pump();
      await t.pump();
      expect(find.byTooltip('Settings'), findsOneWidget);
      binding.platformDispatcher.localesTestValue = const [Locale('zh', 'CN')];
      await t.pump();
      await t.pump();
      expect(find.byTooltip('设置'), findsOneWidget);
      expect(adapter.loads, 1);
      await t.pumpWidget(const SizedBox.shrink());
    },
  );
  testWidgets(
    'version warnings allow focus, major errors block it and recover',
    (t) async {
      final rig = (await t.runAsync(DollRig.load))!;
      addTearDown(rig.image.dispose);
      final row = seat('project', 1, 'working');
      final adapter = MockOrca()
        ..delayed = Future.value(
          SessionList(sessions: [row], versionWarning: '1.5.0'),
        );
      await t.pumpWidget(DesktopClassroom(rig: rig, adapter: adapter));
      await t.pump();
      expect(find.textContaining('警告 · Orca 1.5.0'), findsOneWidget);
      await t.tap(find.byType(Doll));
      await t.pump();
      expect(adapter.focused, 'term1');
      adapter
        ..focused = null
        ..delayed = null
        ..disconnected = const VersionFailure('2.0.0');
      await t.pump(const Duration(seconds: 3));
      await t.pump();
      expect(find.textContaining('错误 · Orca 2.0.0'), findsOneWidget);
      await t.tap(find.byType(Doll));
      await t.pump();
      expect(adapter.focused, isNull);
      adapter
        ..disconnected = null
        ..rows = [row];
      await t.pump(const Duration(seconds: 5));
      await t.pump();
      expect(find.textContaining('错误 · Orca'), findsNothing);
      expect(find.textContaining('警告 · Orca'), findsNothing);
      await t.pumpWidget(const SizedBox.shrink());
    },
  );
  const defaultDetails = (
    tint: 0,
    eyes: 0,
    size: 0,
    gap: 0,
    brow: 0,
    mouth: 0,
    cheeks: 0,
    glasses: 0,
  );
  testWidgets(
    'wake refreshes immediately and discards late pre-sleep snapshots',
    (t) async {
      final rig = (await t.runAsync(DollRig.load))!;
      addTearDown(rig.image.dispose);
      final adapter = MockOrca()..rows = [seat('old', 1, 'working')];
      await t.pumpWidget(DesktopClassroom(rig: rig, adapter: adapter));
      await t.pump();
      Future<void> event(String name) async {
        await t.binding.defaultBinaryMessenger.handlePlatformMessage(
          'ai1st/overlay',
          const StandardMethodCodec().encodeMethodCall(MethodCall(name)),
          null,
        );
        await t.pump();
      }

      final stale = Completer<SessionList>();
      adapter.delayed = stale.future;
      await t.pump(const Duration(seconds: 3));
      expect(adapter.loads, 2);
      await event('systemSleep');
      await t.pump(const Duration(seconds: 15));
      expect(adapter.loads, 2);
      final fresh = Completer<SessionList>();
      adapter.delayed = fresh.future;
      await event('systemWake');
      expect(adapter.loads, 3);
      await t.tap(find.byType(Doll));
      expect(adapter.focused, isNull);
      adapter.delayed = null;
      adapter.rows = [seat('new', 2, 'waiting')];
      fresh.complete(SessionList(sessions: adapter.rows!));
      await t.pump();
      await t.pump();
      expect(find.text('new'), findsOneWidget);
      stale.complete(SessionList(sessions: [seat('old', 1, 'working')]));
      await t.pump();
      expect(find.text('old'), findsNothing);
      await t.pump(const Duration(seconds: 3));
      expect(adapter.loads, 4);
      await t.tap(find.byType(Doll));
      await t.pump();
      expect(adapter.focused, 'term2');
      await t.pumpWidget(const SizedBox.shrink());
    },
  );

  testWidgets(
    'summary setting persists and hides excerpts while retaining attention status',
    (t) async {
      final rig = (await t.runAsync(DollRig.load))!;
      addTearDown(rig.image.dispose);
      final prefs = TestPreferences();
      final adapter = MockOrca()
        ..rows = [
          seat(
            'feature',
            1,
            'working',
            project: 'Garden',
            repoId: 'x',
            prompt: 'secret prompt',
            toolName: 'Edit',
          ),
          seat(
            'review',
            2,
            'done',
            project: 'Garden',
            repoId: 'x',
            unread: true,
            reply: 'secret result',
          ),
        ];
      Future<void> launch() async {
        await t.pumpWidget(
          DesktopClassroom(
            rig: rig,
            adapter: adapter,
            settings: await ClassroomSettings.load(prefs),
            preferences: prefs,
          ),
        );
        await t.pump();
      }

      await launch();
      await t.tap(find.byIcon(Icons.settings_outlined));
      await t.pump();
      final toggle = find.byKey(const ValueKey('summary'));
      expect(t.widget<Switch>(toggle).value, isTrue);
      await t.tap(toggle);
      await t.pump();
      expect((await ClassroomSettings.load(prefs)).showSummary, isFalse);
      await t.pumpWidget(const SizedBox.shrink());
      await launch();
      await t.tap(find.byType(Doll));
      await t.pump();
      await t.pump(const Duration(milliseconds: 250));
      final mouse = await t.createGesture(kind: PointerDeviceKind.mouse);
      await mouse.addPointer(location: const Offset(1, 1));
      for (final id in ['review:tab:2', 'feature:tab:1']) {
        await mouse.moveTo(t.getCenter(find.byKey(ValueKey(id))));
        await t.pump();
        expect(find.textContaining('1 人需关注'), findsOneWidget);
        expect(find.textContaining('secret'), findsNothing);
        expect(find.textContaining('Edit'), findsNothing);
        expect(
          t.widget<WorkspaceBubble>(find.byType(WorkspaceBubble)).summary,
          isNull,
        );
      }
      await mouse.removePointer();
      await t.pumpWidget(const SizedBox.shrink());
    },
  );

  testWidgets(
    'offline seats cannot switch, polling recovers after runtime restart',
    (t) async {
      final rig = (await t.runAsync(DollRig.load))!;
      addTearDown(rig.image.dispose);
      final adapter = MockOrca()..rows = [seat('project', 1, 'working')];
      await t.pumpWidget(DesktopClassroom(rig: rig, adapter: adapter));
      await t.pump();
      adapter.disconnected = const OrcaCliMissing();
      await t.pump(const Duration(seconds: 3));
      await t.pump();
      expect(find.textContaining('请安装 Orca'), findsOneWidget);
      await t.tap(find.byType(Doll));
      await t.pump();
      expect(adapter.focused, isNull);
      adapter.disconnected = const FormatException();
      await t.pump(const Duration(seconds: 5));
      await t.pump();
      expect(find.textContaining('数据不兼容'), findsOneWidget);
      adapter.disconnected = null;
      await t.pump(const Duration(seconds: 5));
      await t.pump();
      expect(find.textContaining('数据不兼容'), findsNothing);
      await t.tap(find.byType(Doll));
      await t.pump();
      expect(adapter.focused, 'term1');
      await t.pumpWidget(const SizedBox.shrink());
    },
  );

  test(
    'uniform follows project across workspaces, face and hair follow individual seats',
    () {
      final one = seat('a', 2, 'working', project: 'garden', repoId: 'x');
      final two = seat('b', 3, 'working', project: 'garden', repoId: 'x');
      final other = seat('c', 4, 'working', project: 'garden', repoId: 'y');
      final styles = const Wardrobe()
          .select(one, StylePart.shirt, 2)
          .select(one, StylePart.pants, 0)
          .select(one, StylePart.shoes, 0)
          .select(two, StylePart.face, 2)
          .select(two, StylePart.hair, 1);
      final legacy = Wardrobe.decode(
        '{"agent/${one.id}":{"hair":4,"nose":2,"phones":1,"glasses":3},"agent/${two.id}":{"hair":5,"tint":3}}',
      );
      expect(legacy.outfit(one).hair, 1);
      expect(legacy.outfit(two).hair, 0);
      expect(legacy.outfit(two).details.tint, 3);
      expect(legacy.outfit(one).details.glasses, 3);
      expect(legacy.encode(), isNot(contains('nose')));
      expect(legacy.encode(), isNot(contains('phones')));
      final loaded = Wardrobe.decode(styles.encode());
      expect(loaded.outfit(one), (
        shirt: 2,
        pants: 0,
        shoes: 0,
        hair: 0,
        face: 0,
        details: defaultDetails,
      ));
      expect(loaded.outfit(two), (
        shirt: 2,
        pants: 0,
        shoes: 0,
        hair: 1,
        face: 2,
        details: defaultDetails,
      ));
      expect(loaded.outfit(other), const Wardrobe().outfit(other));
      expect(loaded.reset(two, uniform: true).outfit(two), (
        shirt: 1,
        pants: 1,
        shoes: 1,
        hair: 1,
        face: 2,
        details: defaultDetails,
      ));
      expect(loaded.reset(two, uniform: false).outfit(two), loaded.outfit(one));
      expect(
        Wardrobe.decode('broken').outfit(one),
        const Wardrobe().outfit(one),
      );
    },
  );
  test('initialization keeps manual scopes and explicit resets intact', () {
    final a = seat('a', 1, 'working', repoId: 'one');
    final b = seat('b', 2, 'working', repoId: 'two');
    final manual = const Wardrobe()
        .select(a, StylePart.shirt, 4)
        .select(b, StylePart.hair, 3);
    final first = manual.initialize([a, b], Random(42));
    for (final part in StylePart.values) {
      final owner = part.uniform ? a : b;
      expect(first.choice(owner, part), manual.choice(owner, part));
    }
    final data = jsonDecode(first.encode()) as Map;
    expect(
      data['agent/${a.id}'].keys,
      unorderedEquals(
        StylePart.values
            .where((part) => !part.uniform)
            .map((part) => part.name),
      ),
    );
    expect(
      data['project/${b.worktree.projectId}'].keys,
      unorderedEquals(['shirt', 'pants', 'shoes']),
    );
    expect(
      first.encode(),
      isNot(manual.initialize([a, b], Random(7)).encode()),
    );
    final reset = first.reset(a, uniform: true).reset(a, uniform: false);
    final restored = Wardrobe.decode(reset.encode());
    expect(restored.initialize([a, b], Random(99)), same(restored));
    expect(restored.outfit(a), const Wardrobe().outfit(a));
    expect(restored.outfit(b), first.outfit(b));
  });

  testWidgets(
    'random styles are saved once including hidden seats and later arrivals',
    (t) async {
      final rig = (await t.runAsync(DollRig.load))!;
      addTearDown(rig.image.dispose);
      final prefs = TestPreferences();
      prefs.values[ClassroomSettings.compactKey] = true;
      final a = seat('main', 1, 'waiting', repoId: 'x');
      final b = seat('other', 2, 'working', repoId: 'x');
      final hidden = seat('hidden', 3, 'working', repoId: 'y');
      final adapter = MockOrca()..rows = [a, b, hidden];
      Future<void> launch() async {
        await t.pumpWidget(
          DesktopClassroom(
            rig: rig,
            adapter: adapter,
            settings: await ClassroomSettings.load(prefs),
            preferences: prefs,
          ),
        );
        await t.pump();
      }

      await launch();
      expect(find.byType(Doll), findsOneWidget);
      expect(prefs.wardrobeWrites, hasLength(1));
      final first = (await ClassroomSettings.load(prefs)).wardrobe;
      expect(jsonDecode(first.encode()), hasLength(5));
      expect(t.widget<Doll>(find.byType(Doll)).outfit, first.outfit(a));
      for (final part in StylePart.values.where((part) => part.uniform)) {
        expect(first.choice(a, part), first.choice(b, part));
      }
      await t.pumpWidget(const SizedBox.shrink());
      adapter.rows = [hidden, b, a];
      await launch();
      await t.pump(const Duration(seconds: 3));
      expect(prefs.wardrobeWrites, hasLength(1));
      expect(t.widget<Doll>(find.byType(Doll)).outfit, first.outfit(a));
      final lateSeat = seat('extra', 4, 'working', repoId: 'x');
      adapter.rows = [a, lateSeat];
      await t.pump(const Duration(seconds: 3));
      await t.pump();
      expect(prefs.wardrobeWrites, hasLength(2));
      final updated = (await ClassroomSettings.load(prefs)).wardrobe;
      expect(jsonDecode(updated.encode()), hasLength(6));
      for (final seat in [a, b, hidden]) {
        expect(updated.outfit(seat), first.outfit(seat));
      }
      expect(updated.outfit(lateSeat).shirt, first.outfit(a).shirt);
      await t.pumpWidget(const SizedBox.shrink());
    },
  );

  testWidgets('right click and settings edit the same saved appearance', (
    t,
  ) async {
    final rig = (await t.runAsync(DollRig.load))!;
    addTearDown(rig.image.dispose);
    final prefs = TestPreferences();
    final adapter = MockOrca()
      ..rows = [
        seat('main', 1, 'working', project: 'garden', repoId: 'x'),
        seat('feature', 2, 'waiting', project: 'garden', repoId: 'x'),
        seat('other', 3, 'done', project: 'garden', repoId: 'y'),
      ];
    // Simulate previously edited users so this test starts with known defaults.
    final rows = adapter.rows!;
    prefs.values[Wardrobe.key] = const Wardrobe()
        .select(rows[0], StylePart.hair, 1)
        .select(rows[1], StylePart.hair, 0)
        .select(rows[2], StylePart.shirt, 1)
        .encode();
    Future<void> launch() async {
      await t.pumpWidget(
        DesktopClassroom(
          rig: rig,
          adapter: adapter,
          settings: await ClassroomSettings.load(prefs),
          preferences: prefs,
        ),
      );
      await t.pump();
    }

    Future<void> tap(Finder f) async {
      await t.tap(f);
      await t.pump();
    }

    final preview = find.descendant(
      of: find.byType(AppearancePanel),
      matching: find.byType(Doll),
    );
    Outfit current() => t.widget<Doll>(preview).outfit;
    await launch();
    await t.tap(find.byType(Doll).first, buttons: kSecondaryMouseButton);
    await t.pump();
    expect(find.text('feature · omp'), findsOneWidget);
    expect(adapter.focused, isNull);
    for (final item in ['服装', '砖红', '卡其', '帆布鞋', '造型', '短发', '红脸颊']) {
      await tap(find.text(item));
    }
    expect(current(), (
      shirt: 2,
      pants: 0,
      shoes: 0,
      hair: 2,
      face: 2,
      details: defaultDetails,
    ));
    for (final item in [
      '赤褐',
      '眉眼',
      '杏眼',
      '大',
      '宽',
      '弯眉',
      '面容',
      '猫嘴',
      '雀斑',
      '圆框',
    ]) {
      await tap(find.text(item));
    }
    final custom = current();
    expect(custom.details, (
      tint: 2,
      eyes: 3,
      size: 2,
      gap: 2,
      brow: 2,
      mouth: 2,
      cheeks: 3,
      glasses: 1,
    ));
    for (final action in [
      'waiting_user',
      'working',
      'idle',
      'completed',
      'failed',
      'portrait',
    ]) {
      await tap(find.byTooltip('下一个动作'));
      expect(t.widget<Doll>(preview).action, action);
    }
    expect(t.widget<Doll>(find.byType(Doll).first).outfit, current());
    await tap(find.byTooltip('下一个成员'));
    expect(current(), (
      shirt: 2,
      pants: 0,
      shoes: 0,
      hair: 1,
      face: 0,
      details: defaultDetails,
    ));
    await tap(find.byTooltip('下一个项目'));
    expect(current().shirt, 1);
    await t.pumpWidget(const SizedBox.shrink());
    await launch();
    await tap(find.byIcon(Icons.settings_outlined));
    await tap(find.text('学生外观'));
    expect(current().shirt, 2);
    await tap(find.byTooltip('下一个成员'));
    expect(current(), custom);
    await tap(find.byTooltip('重置个人外观'));
    expect(current(), (
      shirt: 2,
      pants: 0,
      shoes: 0,
      hair: 0,
      face: 0,
      details: defaultDetails,
    ));
    await tap(find.text('服装'));
    await tap(find.byTooltip('重置服装'));
    expect(current().shirt, 1);
    await tap(find.byTooltip('返回设置'));
    expect(find.byType(Slider), findsOneWidget);
    await t.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('restore both settings after recreating the classroom', (
    t,
  ) async {
    final rig = (await t.runAsync(DollRig.load))!;
    addTearDown(rig.image.dispose);
    final prefs = TestPreferences();
    final gear = find.byIcon(Icons.settings_outlined);
    Future<void> launch() async {
      await t.pumpWidget(
        DesktopClassroom(
          rig: rig,
          adapter: MockOrca(),
          settings: await ClassroomSettings.load(prefs),
          preferences: prefs,
        ),
      );
      await t.pump();
      await t.tap(gear);
      await t.pump();
    }

    await launch();
    expect(
      t.widget<Switch>(find.byKey(const ValueKey('compact'))).value,
      isFalse,
    );
    await t.tap(find.byKey(const ValueKey('compact')));
    await t.pump();
    await t.tapAt(t.getTopLeft(find.byType(Slider)) + const Offset(17, 14));
    await t.pump();
    await t.pumpWidget(const SizedBox.shrink());
    await launch();
    expect(
      t.widget<Switch>(find.byKey(const ValueKey('compact'))).value,
      isTrue,
    );
    expect(t.widget<Slider>(find.byType(Slider)).value, .6);
    expect(find.byType(Doll), findsOneWidget);
    await t.tap(find.byKey(const ValueKey('compact')));
    await t.pump();
    expect((await ClassroomSettings.load(prefs)).compact, isFalse);
    await t.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('Zoom scales the seats in place, centers each page, and resets', (
    t,
  ) async {
    final rig = (await t.runAsync(DollRig.load))!;
    addTearDown(rig.image.dispose);
    await t.binding.setSurfaceSize(const Size(810, 800));
    addTearDown(() => t.binding.setSurfaceSize(null));
    final adapter = MockOrca()
      ..rows = [for (int i = 0; i < 5; i++) seat('row$i', i, 'working')];
    final prefs = TestPreferences();
    await t.pumpWidget(
      DesktopClassroom(rig: rig, adapter: adapter, preferences: prefs),
    );
    await t.pump();
    final gear = find.byIcon(Icons.settings_outlined);
    final dolls = find.byType(Doll);
    void checkLayout(double factor) {
      final first = t.getRect(dolls.first);
      expect(first.width, closeTo(119.2 * factor, .01));
      expect(first.right - first.width * 3 / 36, closeTo(810, .01));
      expect(
        (t.getCenter(gear).dy - 15 + t.getBottomLeft(dolls.last).dy) / 2,
        closeTo(400, .01),
      );
    }

    checkLayout(1);
    await t.tap(gear);
    await t.pump();
    expect(find.text('1.0×'), findsOneWidget);
    final slider = find.byType(Slider);
    final center = t.getCenter(slider);
    await t.tapAt(t.getTopRight(slider) + const Offset(-17, 14));
    await t.pump();
    expect(prefs.values[ClassroomSettings.zoomKey], 1.6);
    checkLayout(1.6);
    expect(t.getCenter(slider), center);
    await t.tapAt(t.getTopLeft(slider) + const Offset(17, 14));
    await t.pump();
    expect(prefs.values[ClassroomSettings.zoomKey], .6);
    checkLayout(.6);
    expect(dolls, findsNWidgets(5));
    await t.tap(find.text('重置'));
    await t.pump();
    expect(prefs.values[ClassroomSettings.zoomKey], 1);
    checkLayout(1);
    await t.tap(gear);
    await t.pump();
    expect(slider, findsNothing);
    await t.pumpWidget(const SizedBox.shrink());
  });

  test('task excerpts and result summaries keep caveats and hide code', () {
    expect(
      seatSummary(
        seat('A', 1, 'working', prompt: '**检查项目**', toolName: 'Read').agent,
      ),
      'Read · 检查项目',
    );
    expect(
      seatSummary(seat('A', 1, 'done', reply: '已改好。测试通过。打包尚未验证。').agent),
      '已改好。 打包尚未验证。',
    );
    expect(
      seatSummary(seat('A', 1, 'done', prompt: '修复卡顿').agent),
      '未提供完成总结。任务为修复卡顿',
    );
    expect(
      seatSummary(
        seat('A', 1, 'done', reply: '已处理。\n```js\nsecret\n```\n已验证。').agent,
      ),
      '已处理。 已验证。',
    );
  });
  testWidgets(
    'done transitions from unread to idle and stays distinct from disconnected',
    (t) async {
      final rig = (await t.runAsync(DollRig.load))!;
      addTearDown(rig.image.dispose);
      final adapter = MockOrca()..rows = [seat('A', 1, 'done', unread: true)];
      await t.pumpWidget(DesktopClassroom(rig: rig, adapter: adapter));
      await t.pump();
      final doll = find.byType(Doll);
      double opacity() => t
          .widget<Opacity>(
            find.ancestor(of: doll, matching: find.byType(Opacity)).first,
          )
          .opacity;
      expect(t.widget<Doll>(doll).action, 'completed');
      expect(adapter.rows!.first.attention, isTrue);
      for (final connected in [true, false]) {
        adapter.rows = [seat('A', 1, 'done', connected: connected)];
        await t.pump(const Duration(seconds: 3));
        await t.pump();
        expect(t.widget<Doll>(doll).action, 'idle');
        expect(opacity(), connected ? 1 : .48);
        expect(adapter.rows!.first.attention, isFalse);
      }
      await t.pumpWidget(const SizedBox.shrink());
    },
  );
  testWidgets(
    'collapse does not focus, failed navigation does not reveal, failed reveal is distinct',
    (t) async {
      final rig = (await t.runAsync(DollRig.load))!;
      addTearDown(rig.image.dispose);
      final adapter = MockOrca();
      int attempts = 0;
      await t.pumpWidget(
        DesktopClassroom(
          rig: rig,
          adapter: adapter,
          revealOrca: () async {
            expect(adapter.focused, isNotNull);
            if (++attempts == 1) throw StateError('hidden');
          },
        ),
      );
      await t.pump();
      Future<void> tap(Finder f) async {
        await t.tap(f);
        await t.pump();
        await t.pump(const Duration(milliseconds: 250));
      }

      final first = find.byType(Doll).first;
      await tap(first);
      await tap(find.text('收起'));
      expect(adapter.focused, isNull);
      expect(find.byType(Doll), findsNWidgets(2));
      await tap(first);
      adapter.fail = true;
      await tap(first);
      expect(attempts, 0);
      expect(find.text('无法定位终端'), findsOneWidget);
      expect(find.textContaining('全部 ·'), findsNothing);
      await t.pump(const Duration(seconds: 3));
      expect(find.text('无法定位终端'), findsNothing);
      expect(find.textContaining('全部 ·'), findsNothing);
      adapter.fail = false;
      await tap(first);
      expect(find.text('未能唤起 Orca'), findsOneWidget);
      await tap(first);
      expect(attempts, 2);
      expect(find.byType(Doll), findsNWidgets(2));
      await t.pumpWidget(const SizedBox.shrink());
    },
  );

  testWidgets(
    'one plate per project across workspaces, hover details and focus exact member',
    (t) async {
      final rig = (await t.runAsync(DollRig.load))!;
      addTearDown(rig.image.dispose);
      final adapter = MockOrca()
        ..rows = [
          seat(
            'feature',
            1,
            'working',
            project: 'Garden',
            repoId: 'a',
            prompt: '整理布局',
            toolName: 'Edit',
          ),
          seat('main', 2, 'waiting', project: 'Garden', repoId: 'a'),
          seat('other', 3, 'working', project: 'Garden', repoId: 'b'),
        ];
      await t.binding.setSurfaceSize(const Size(640, 800));
      addTearDown(() => t.binding.setSurfaceSize(null));
      await t.pumpWidget(DesktopClassroom(rig: rig, adapter: adapter));
      await t.pump();
      expect(find.textContaining('全部 ·'), findsNothing);
      expect(find.text('Garden'), findsNWidgets(2));
      expect(find.byType(WorkspaceBubble), findsNothing);
      expect(find.text('main'), findsNothing);
      await t.tap(find.byIcon(Icons.settings_outlined));
      await t.pump();
      await t.tap(find.byKey(const ValueKey('compact')));
      await t.pump();
      await t.tap(find.byIcon(Icons.settings_outlined));
      await t.pump();
      expect(find.textContaining('关注 ·'), findsNothing);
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
      expect(find.text('Edit · 整理布局'), findsOneWidget);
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
    expect(rows.first.action, 'idle');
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
      await t.tap(find.byIcon(Icons.settings_outlined));
      await t.pump();
      await t.tap(find.byKey(const ValueKey('compact')));
      await t.pump();
      await t.tap(find.byIcon(Icons.settings_outlined));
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
      final next = find.textContaining('下一组');
      final nextPosition = t.getCenter(next);
      await t.tap(next);
      await t.pump();
      await t.pump(const Duration(milliseconds: 250));
      expect(t.getCenter(student(5)), original);
      expect(t.getCenter(next), nextPosition);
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
    'unchanged hit regions skip native updates across blinks and polls',
    (t) async {
      final rig = (await t.runAsync(DollRig.load))!;
      addTearDown(rig.image.dispose);
      const channel = MethodChannel('ai1st/overlay');
      final messenger = t.binding.defaultBinaryMessenger;
      var sends = 0;
      messenger.setMockMethodCallHandler(channel, (call) async {
        if (call.method == 'setInteractiveRegions') sends++;
        return null;
      });
      addTearDown(() => messenger.setMockMethodCallHandler(channel, null));
      final adapter = MockOrca()..rows = [seat('A', 1, 'waiting')];
      await t.pumpWidget(DesktopClassroom(rig: rig, adapter: adapter));
      await t.pump();
      final initial = sends;
      expect(initial, greaterThan(0));
      for (var i = 0; i < 60; i++) {
        await t.pump(const Duration(milliseconds: 100));
      }
      expect(sends - initial, 0);
      await t.tap(find.byIcon(Icons.settings_outlined));
      await t.pump();
      expect(sends, initial + 1);
      await t.tap(find.byTooltip('关闭设置'));
      await t.pump();
      expect(sends, initial + 2);
      adapter.rows = [seat('A', 1, 'working')];
      await t.pump(const Duration(seconds: 3));
      await t.pump(const Duration(milliseconds: 150));
      expect(sends, greaterThan(initial + 2));
      await t.pumpWidget(const SizedBox.shrink());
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
      expect(find.text('omp · 3 · 已完成 · 已读'), findsOneWidget);
      expect(find.text('已合并。 测试通过。'), findsOneWidget);
      await mouse.moveTo(const Offset(2, 2));
      await t.pump();
      await t.tap(find.text('A'));
      await t.pump();
      expect(hits(left), isFalse);
      adapter.rows = [for (int i = 0; i < 5; i++) seat('row$i', i, 'working')];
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
