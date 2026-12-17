// Opt-in local smoke test. Requires one visible project in each running source.
// This test only reads metadata and never opens a session or saves settings.
import 'dart:async';
import 'dart:io';
import 'package:ai_1st_school_overlay/classroom.dart';
import 'package:ai_1st_school_overlay/classroom_settings.dart';
import 'package:ai_1st_school_overlay/doll.dart';
import 'package:ai_1st_school_overlay/orca_adapter.dart';
import 'package:ai_1st_school_overlay/sources.dart';
import 'package:ai_1st_school_overlay/workspace_bubble.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

// Let network and process I/O run on the real clock during widget tests.
class _LiveSource implements SessionAdapter {
  _LiveSource(this.adapter);
  final SessionAdapter adapter;

  final first = Completer<SessionList>();
  @override
  SessionSource get source => adapter.source;
  bool closed = false;
  @override
  void close() {
    closed = true;
    adapter.close();
  }

  @override
  Future<SessionList> loadSnapshot() => first.future;
  Future<void> read(WidgetTester tester) async {
    final value = (await tester.runAsync(() => adapter.loadSnapshot()))!;
    if (!first.isCompleted) first.complete(value);
  }

  @override
  Future<void> focusSession(SessionSnapshot s) =>
      throw StateError('Unexpected navigation');
}

void main() {
  final project = Platform.environment['AI1_T3_PROJECT'];
  testWidgets('switch sources using live local sessions', (tester) async {
    final saved = HttpOverrides.current;
    HttpOverrides.global = null;
    addTearDown(() {
      HttpOverrides.global = saved;
    });
    final rig = (await tester.runAsync(DollRig.load))!;
    addTearDown(rig.image.dispose);
    final opened = <_LiveSource>[];
    await tester.pumpWidget(
      DesktopClassroom(
        rig: rig,
        adapter: OrcaAdapter(),
        settings: ClassroomSettings(
          folders: [project!],
          language: AppLanguage.en,
        ),
        sourceFactory: (s, orca, folders) {
          expect(opened.every((a) => a.closed), isTrue);
          final live = _LiveSource(createSource(s, orca, folders));
          opened.add(live);
          return live;
        },
      ),
    );
    for (final source in [...SessionSource.values, SessionSource.orca]) {
      if (source != SessionSource.orca || opened.length > 1) {
        await tester.tap(find.text(source.label));
        await tester.pump();
      }
      final adapter = opened.last;
      expect(adapter.source, source);
      await adapter.read(tester);
      await tester.pump();
      expect(adapter.first.isCompleted, isTrue);
      final sessions = (await adapter.first.future).sessions;
      expect(sessions, isNotEmpty);
      await tester.pump();
      final plates = tester.widgetList<ProjectPlate>(find.byType(ProjectPlate));
      expect(plates, isNotEmpty);
      expect(
        plates.every(
          (p) => sessions.any((s) => s.worktree.projectName == p.name),
        ),
        isTrue,
      );
      if (opened.length == 1) {
        await tester.tap(find.byIcon(Icons.settings_outlined));
        await tester.pump();
      }
    }
    await tester.pumpWidget(const SizedBox.shrink());
    expect(opened.every((a) => a.closed), isTrue);
  }, skip: project == null);
}
