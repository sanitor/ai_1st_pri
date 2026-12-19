// Run explicitly on macOS with flutter test tool/readme_test.dart.
// Only render the Flutter tree below. Never capture a display or read live sessions.
import 'dart:io';
import 'dart:ui' as ui;
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ai_1st_school_overlay/classroom.dart';
import 'package:ai_1st_school_overlay/classroom_settings.dart';
import 'package:ai_1st_school_overlay/doll.dart';
import 'package:ai_1st_school_overlay/session.dart';
import 'package:ai_1st_school_overlay/wardrobe.dart';

class _Demo implements SessionAdapter {
  _Demo(this.zh);
  final bool zh;
  late final seats = [
    for (final (i, name) in [
      'Orchard',
      'Paper Kite',
      'Paper Kite',
      'Paper Kite',
      'Paper Kite',
      'Pebble',
    ].indexed)
      SessionSnapshot(
        worktree: WorkspaceSnapshot(
          worktreeId: 'demo-$i',
          displayName: [
            'seedlings',
            'print-preview',
            'cover-art',
            'bookmarks',
            'page-turn',
            'tides',
          ][i],
          status: 'demo',
          repo: name,
          repoId: name,
          unread: i == 3,
          agents: const [],
        ),
        agent: AgentSnapshot(
          paneKey: 'seat-$i',
          agentType: 'Codex',
          state: [
            AgentState.working,
            AgentState.waiting,
            AgentState.working,
            AgentState.done,
            AgentState.done,
            AgentState.done,
          ][i],
          lastAssistantMessage: zh
              ? '印刷版也要保留封面插图吗？'
              : 'Should I include the cover art in the print edition?',
        ),
        terminalHandle: 'demo-$i',
      ),
  ];
  @override
  SessionSource get source => SessionSource.orca;
  @override
  void close() {}
  @override
  Future<void> focusSession(SessionSnapshot session) =>
      throw StateError('Preview only');
  @override
  Future<SessionList> loadSnapshot() async => SessionList(sessions: seats);
  Wardrobe get styles {
    var w = const Wardrobe();
    for (final (i, seat) in seats.indexed) {
      w = w
          .select(seat, StylePart.shirt, [4, 0, 0, 0, 0, 3][i])
          .select(seat, StylePart.hair, [1, 3, 0, 1, 2, 0][i])
          .select(seat, StylePart.tint, [4, 4, 1, 3, 2, 5][i])
          .select(seat, StylePart.glasses, [1, 0, 2, 0, 0, 1][i])
          .select(seat, StylePart.cheeks, [0, 2, 0, 0, 3, 0][i])
          .select(seat, StylePart.eyes, [1, 3, 1, 4, 2, 1][i]);
    }
    return w;
  }
}

// A fictional desktop wallpaper, painted underneath the transparent overlay.
void wallpaper(Canvas c, Rect bounds, bool zh) {
  c.drawRect(
    bounds,
    Paint()
      ..shader = const LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [Color(0xffd4eeeb), Color(0xfffff5da)],
      ).createShader(bounds),
  );
  final grid = Paint()
    ..color = const Color(0x20588478)
    ..strokeWidth = .6;
  for (double x = 12; x < bounds.width; x += 24) {
    c.drawLine(Offset(x, 0), Offset(x, bounds.height), grid);
  }
  for (double y = 12; y < bounds.height; y += 24) {
    c.drawLine(Offset(0, y), Offset(bounds.width, y), grid);
  }
  const ink = Color(0xff274e49);
  void label(String value, double y, double size, String font) {
    final text = TextPainter(
      text: TextSpan(
        text: value,
        style: TextStyle(color: ink, fontFamily: font, fontSize: size),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    text.paint(c, Offset(39, y));
    text.dispose();
  }

  label('AI 1st Pri.', 42, 56, 'Headline');
  label(
    zh ? 'AI 一小 · 编程智能体的桌面教室' : 'A tiny classroom for coding agents',
    119,
    20,
    'Arial',
  );
  final trail = Path()
    ..moveTo(390, 107)
    ..cubicTo(522, 193, 557, 22, 491, 74)
    ..cubicTo(440, 116, 568, 156, 612, 82);
  final pen = Paint()
    ..color = const Color(0xff568f85)
    ..style = PaintingStyle.stroke
    ..strokeWidth = 1.7
    ..strokeJoin = StrokeJoin.round
    ..strokeCap = StrokeCap.round;
  final metric = trail.computeMetrics().first;
  for (double i = 0; i < metric.length; i += 10) {
    c.drawPath(metric.extractPath(i, i + 4), pen);
  }
  final plane = Path()
    ..moveTo(594, 60)
    ..lineTo(670, 37)
    ..lineTo(640, 100)
    ..lineTo(622, 78)
    ..lineTo(610, 84)
    ..lineTo(612, 69)
    ..close();
  c.drawPath(plane, Paint()..color = const Color(0xfffff9e7));
  c.drawPath(plane, pen);
  c.drawPath(
    Path()
      ..moveTo(612, 69)
      ..lineTo(670, 37)
      ..lineTo(622, 78)
      ..lineTo(610, 84),
    pen,
  );
  c.drawCircle(
    const Offset(156, 477),
    58,
    Paint()..color = const Color(0xffffdb8c),
  );
  c.drawPath(
    Path()
      ..moveTo(0, 454)
      ..cubicTo(212, 528, 319, 337, 590, 437)
      ..lineTo(810, 515)
      ..lineTo(810, 532)
      ..lineTo(0, 532)
      ..close(),
    Paint()..color = const Color(0xffb7daca),
  );
  c.drawPath(
    Path()
      ..moveTo(0, 418)
      ..cubicTo(236, 423, 189, 524, 429, 475)
      ..quadraticBezierTo(716, 405, 810, 480)
      ..lineTo(810, 532)
      ..lineTo(0, 532)
      ..close(),
    Paint()..color = const Color(0xff87b8a7),
  );
  c.drawPath(
    Path()
      ..moveTo(0, 511)
      ..quadraticBezierTo(128, 469, 300, 497)
      ..quadraticBezierTo(514, 541, 810, 485)
      ..lineTo(810, 532)
      ..lineTo(0, 532)
      ..close(),
    Paint()..color = const Color(0xff63978a),
  );
}

void main() {
  testWidgets('README screenshots with fictional projects', (t) async {
    final rig = (await t.runAsync(() async {
      const fonts = '/System/Library/Fonts/Supplemental';
      Future<void> load(String family, List<String> files) async {
        final loader = FontLoader(family);
        for (final file in files) {
          loader.addFont(
            File(file).readAsBytes().then((b) => ByteData.sublistView(b)),
          );
        }
        await loader.load();
      }

      for (final font in ['Roboto', 'Arial']) {
        await load(font, ['$fonts/Arial Unicode.ttf', '$fonts/Arial Bold.ttf']);
      }
      await load('Chinese', ['$fonts/Arial Unicode.ttf']);
      await load('Headline', ['$fonts/Georgia Bold.ttf']);
      await load('MaterialIcons', [
        'build/unit_test_assets/fonts/MaterialIcons-Regular.otf',
      ]);
      return DollRig.load();
    }))!;
    addTearDown(rig.image.dispose);
    await t.binding.setSurfaceSize(const Size(810, 532));
    for (final zh in [false, true]) {
      final demo = _Demo(zh);
      final key = GlobalKey();
      await t.pumpWidget(
        RepaintBoundary(
          key: key,
          child: DesktopClassroom(
            rig: rig,
            adapter: demo,
            settings: ClassroomSettings(
              wardrobe: demo.styles,
              language: zh ? AppLanguage.zh : AppLanguage.en,
            ),
          ),
        ),
      );
      Future<void> settle() async {
        await t.pump();
        await t.pump(const Duration(milliseconds: 450));
        await t.pump(const Duration(milliseconds: 100));
      }

      Future<void> save(String name, [String? panel]) async {
        // Flutter tests use square Ahem glyphs for unstyled text.
        for (final element in find.byType(RichText).evaluate()) {
          final paragraph = element.renderObject! as RenderParagraph;
          final span = paragraph.text as TextSpan;
          if (span.style?.fontFamily == null && span.text != null) {
            paragraph.text = TextSpan(
              text: span.text,
              style: (span.style ?? const TextStyle()).copyWith(
                fontFamily: zh ? 'Chinese' : 'Arial',
              ),
            );
          }
        }
        await t.pump();
        final crop = panel == null
            ? const Rect.fromLTWH(0, 0, 810, 532)
            : t.getRect(find.byKey(ValueKey(panel)));
        final boundary =
            key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
        await t.runAsync(() async {
          final frame = await boundary.toImage(pixelRatio: 2);
          final recorder = ui.PictureRecorder();
          final c = Canvas(recorder)..scale(2);
          final bounds = Offset.zero & crop.size;
          c.drawRect(bounds, Paint()..color = const Color(0xffe0f0ee));
          if (panel == null) wallpaper(c, bounds, zh);
          c.drawImageRect(
            frame,
            Rect.fromLTWH(
              crop.left * 2,
              crop.top * 2,
              crop.width * 2,
              crop.height * 2,
            ),
            bounds,
            Paint(),
          );
          final picture = recorder.endRecording();
          final image = await picture.toImage(
            (crop.width * 2).round(),
            (crop.height * 2).round(),
          );
          final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
          await File(
            "../../docs/screenshots/$name${zh ? '-zh' : ''}.png",
          ).writeAsBytes(bytes!.buffer.asUint8List());
          image.dispose();
          picture.dispose();
          frame.dispose();
        });
      }

      await settle();
      await t.tap(find.text('Paper Kite'));
      await settle();
      final mouse = await t.createGesture(kind: PointerDeviceKind.mouse);
      await mouse.addPointer();
      await mouse.moveTo(t.getCenter(find.text('Paper Kite')));
      await settle();
      await save('classroom');
      await mouse.removePointer();
      await t.tap(find.byIcon(Icons.settings_outlined));
      await settle();
      await save('settings', 'zoom-panel');
      await t.tap(find.text(zh ? '学生外观' : 'Student appearance'));
      await settle();
      await t.tap(find.byIcon(Icons.chevron_right).first);
      await settle();
      await save('appearance', 'appearance-panel');
      await t.pumpWidget(const SizedBox.shrink());
    }
  });
}
