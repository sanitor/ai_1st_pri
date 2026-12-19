import 'dart:io';
import 'dart:ui';
import 'package:ai_1st_school_overlay/doll.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test('every pose composes with custom portraits and hit masks', () async {
    final rig = await DollRig.load();
    addTearDown(rig.image.dispose);
    final layers = rig.data['layers'] as Map;
    for (final entry in layers.entries) {
      final rect = entry.value as List;
      expect(rect[4], greaterThanOrEqualTo(0), reason: entry.key);
      expect(rect[5], greaterThanOrEqualTo(0), reason: entry.key);
      // The desktop pins the last three transparent columns offscreen.
      if (entry.key.startsWith('head/')) {
        expect(
          rect[4] + rect[2],
          lessThanOrEqualTo(286 * 33 / 36),
          reason: entry.key,
        );
      }
      expect(rect[4] + rect[2], lessThanOrEqualTo(286), reason: entry.key);
      expect(rect[5] + rect[3], lessThanOrEqualTo(429), reason: entry.key);
    }
    final bare = Platform.environment['HAIR_SHEET'] != null;
    final height = bare ? 146.0 : 294.0;
    final recorder = PictureRecorder();
    final canvas = Canvas(recorder)
      ..drawColor(const Color(0xfffff6df), BlendMode.src);
    const poses = ['look', 'down', 'idle', 'up', 'done', 'failed'];
    for (int i = 0; i < 6; i++) {
      final Outfit outfit = (
        shirt: [1, 3, 4, 5, 6, 2][i],
        hair: [0, 1, 2, 3, 1, 0][i],
        face: 0,
        pants: i % 4,
        shoes: i % 2,
        details: (
          tint: [0, 1, 5, 4, 2, 3][i],
          brow: i % 4,
          eyes: [1, 5, 2, 3, 4, 1][i],
          size: i % 3,
          gap: i % 3,
          mouth: i % 4,
          cheeks: i % 4,
          glasses: bare ? 0 : [0, 1, 2, 0, 3, 4][i],
        ),
      );
      for (final String pose in rig.data['anchors'].keys) {
        final painter = DollPainter(rig, outfit, pose, false);
        expect(painter.mask, isNotEmpty);
        final row = poses.indexOf(pose);
        canvas.save();
        canvas.translate(i * 196.0, row * height);
        canvas.clipRect(Rect.fromLTWH(0, 0, 196, height));
        painter.paint(canvas, const Size(196, 294));
        canvas.restore();
      }
    }
    final picture = recorder.endRecording();
    addTearDown(picture.dispose);
    final path = Platform.environment[bare ? 'HAIR_SHEET' : 'PORTRAIT_SHEET'];
    if (path != null) {
      final image = await picture.toImage(1176, bare ? 438 : 1764);
      final png = await image.toByteData(format: ImageByteFormat.png);
      await File(path).writeAsBytes(png!.buffer.asUint8List());
      image.dispose();
    }
  });
}
