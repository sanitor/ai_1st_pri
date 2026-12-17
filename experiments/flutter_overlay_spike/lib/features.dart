part of 'doll.dart';

// Follow the painted face, including the oblique views used at the desk.
void _features(Canvas c, DollRig rig, String pose, Outfit outfit, bool blink) {
  final [view, hx, hy] = rig.data['anchors'][pose] as List;
  final [x, y, angle] = rig.data['faces'][view][outfit.hair] as List;
  final d = outfit.details;
  final down = view == 1,
      rest = view == 2,
      dream = view == 3,
      tired = pose == 'tired';
  final eye = d.eyes == 0 ? (outfit.face == 1 ? 2 : 1) : d.eyes;
  final dot = eye == 2;
  final blush = d.cheeks == 2 || d.cheeks == 0 && outfit.face == 2;
  const ink = Color(0xff3c2112),
      cream = Color(0xfffff4da),
      pink = Color(0xffef9875);
  final p = Paint()..strokeCap = StrokeCap.round;
  void oval(double a, double b, double rx, double ry, [Color color = ink]) {
    c.drawOval(
      Rect.fromCenter(center: Offset(a, b), width: rx * 2, height: ry * 2),
      p
        ..color = color
        ..style = PaintingStyle.fill,
    );
  }

  void arc(double top, double w, double h, double weight) {
    c.drawPath(
      Path()
        ..moveTo(-w, top)
        ..quadraticBezierTo(0, top + h, w, top),
      p
        ..style = PaintingStyle.stroke
        ..strokeWidth = weight
        ..color = ink,
    );
  }

  c.save();
  c.translate(hx * .65, hy * .65);
  c.scale(.65 * 336 / 418);
  c.translate(x.toDouble(), y.toDouble() - 325 * 418 / 336 + 404);
  c.rotate(angle.toDouble());
  if (tired) c.translate(2, 4);
  final gap = const [54.0, 46.0, 62.0][d.gap];
  for (final side in [-1.0, 1.0]) {
    c.save();
    c.translate(side * gap, 0);
    if (blush) {
      oval(
        side * (down ? 9 : 16),
        down ? 14 : 21,
        down ? 10 : 14,
        down ? 4 : 6,
        const Color(0x85d7704b),
      );
    }
    if (d.cheeks == 3) {
      for (final a in [0.0, 11.0, 22.0]) {
        oval(
          side * a,
          (down ? 18.0 : 26.0) + (a == 11 ? 5 : 0),
          3,
          3,
          const Color(0xffa65635),
        );
      }
    }
    c.save();
    if (d.glasses != 0 && !down) c.translate(0, rest ? -3 : -6);
    c.rotate(
      side *
          (tired
              ? 0.52
              : rest
              ? 0.4
              : d.brow == 1
              ? 0
              : .13),
    );
    arc(
      down
          ? -32
          : tired
          ? -34
          : dream
          ? -40
          : -37,
      tired || d.brow == 3 ? 18 : 15,
      rest ? 7 : const [-10.0, 0.0, -19.0, -6.0][d.brow],
      d.brow == 3 ? 12 : 7,
    );
    c.restore();
    c.scale(const [1.0, .81, 1.15][d.size]);
    if (pose == 'done') {
      arc(0, 19, -24, 9);
    } else if (blink || pose == 'failed') {
      arc(3, 15, 9, 9);
    } else if (tired) {
      oval(0, 5, dot ? 10 : 16, 15, cream);
      oval(5, 5, dot ? 8 : 13, 14);
      c.rotate(side * .08);
      arc(-6, 21, 1, 8);
    } else if (eye == 5) {
      if (down) c.scale(1, .58);
      oval(0, 0, 22, 22, cream);
      arc(0, 19, -39, 5);
      oval(10, -6, 13, 18);
    } else if (dot) {
      oval(0, 1, 8, down ? 7 : 9);
    } else if (eye == 3) {
      oval(0, 0, 16, down ? 7 : 10);
      arc(-2, 17, -12, 5);
    } else if (eye == 4) {
      oval(0, 0, 16, down ? 11 : 19);
      oval(-5, -4, 5, 5, cream);
      oval(5, 4, 2, 2, cream);
    } else if (down || rest) {
      c.drawPath(
        Path()
          ..moveTo(-12, -6)
          ..quadraticBezierTo(0, -2, 12, -6)
          ..cubicTo(13, 15, -13, 15, -12, -6),
        p
          ..style = PaintingStyle.fill
          ..color = ink,
      );
    } else {
      oval(0, 0, 12, 19);
    }
    c.restore();
  }
  if (pose == "up") {
    oval(0, 48, 18, 20);
    oval(0, 48, 11, 13, pink);
  } else if (pose == 'done' || pose == 'book') {
    final lip = d.glasses == 0 ? 34.0 : 43.0;
    final path = Path()
      ..moveTo(-30, lip)
      ..lineTo(30, lip)
      ..cubicTo(24, 81, -24, 81, -30, lip);
    c.drawPath(
      path,
      p
        ..style = PaintingStyle.fill
        ..color = pink,
    );
    c.drawPath(
      path,
      p
        ..style = PaintingStyle.stroke
        ..color = ink
        ..strokeWidth = 7,
    );
  } else {
    final top = down
        ? 23.0
        : dream
        ? 54.0
        : 48.0;
    if (d.mouth == 2 && !rest) {
      for (final a in [-10.0, 10.0]) {
        c.save();
        c.translate(a, 0);
        arc(top, 10, 12, 5);
        c.restore();
      }
    } else if (d.mouth == 3 && !rest) {
      oval(0, top, 8, down ? 6 : 10);
    } else {
      arc(
        top,
        d.mouth == 1
            ? 22
            : dot
            ? 11
            : tired
            ? 18
            : 16,
        rest
            ? -13
            : d.mouth == 1
            ? 18
            : 12,
        6,
      );
    }
  }
  if (d.glasses != 0) {
    final color = const [
      ink,
      Color(0xff342830),
      Color(0xff293c51),
      Color(0xff974521),
      Color(0xffad7327),
    ][d.glasses];
    final square = d.glasses == 2;
    final radius = down ? 22.0 : 34.0;
    final frameGap = gap.clamp(50.0, 58.0);
    c.translate(0, down ? -1 : 1);
    final pen = Paint()
      ..style = PaintingStyle.stroke
      ..color = color
      ..strokeWidth = (d.glasses == 4 ? 4 : 6)
      ..strokeCap = StrokeCap.round;
    c.drawLine(Offset(39 - frameGap, 0), Offset(frameGap - 39, 0), pen);
    for (final s in [-1.0, 1.0]) {
      c.drawLine(
        Offset(s * (frameGap + 39), 0),
        Offset(s * (frameGap + 56), -8),
        pen,
      );
      c.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromCenter(
            center: Offset(s * frameGap, 0),
            width: 80,
            height: radius * (square ? 1.82 : 2),
          ),
          Radius.circular(square ? 13 : 40),
        ),
        pen,
      );
    }
  }
  c.restore();
}
