import 'dart:async';
import 'dart:convert';
import 'dart:ui' as ui;
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

part 'features.dart';

class DollRig {
  DollRig(this.image, this.data);
  final ui.Image image;
  final Map<String, dynamic> data;
  late final List<List<String>> branches = (data['branches'] as List)
      .map((branch) => List<String>.from(branch))
      .toList(growable: false);

  final _masks = <(int, int, int, int, String), List<Rect>>{};

  Iterable<List> layers(Outfit skin, String pose, bool blink) sync* {
    for (final name in [
      'pants/$pose/${skin.pants}',
      'shoes/$pose/${skin.shoes}',
      'shirt/$pose/${skin.shirt}',
      'head/$pose/${skin.hair}/${skin.details.tint}',
      'hands/$pose',
    ]) {
      final List? layer = data['layers'][name];
      if (layer != null) yield layer;
    }
  }

  // Merge the exported alpha spans first horizontally, then vertically.
  List<Rect> mask(Outfit skin, String pose, bool blink) => _masks.putIfAbsent(
    (skin.hair, skin.shirt, skin.pants, skin.shoes, pose),
    () {
      final grid = List.generate(54, (_) => List.filled(37, false));
      for (final layer in layers(skin, pose, blink)) {
        final spans = List<int>.from(
          data['masks'][layer.length > 6
              ? layer[6]
              : '${layer[0]},${layer[1]}'],
        );
        for (int i = 0; i < spans.length; i += 3) {
          grid[spans[i]].fillRange(spans[i + 1], spans[i + 2], true);
        }
      }
      final result = <Rect>[];
      final last = <(int, int), int>{};
      for (final (y, row) in grid.indexed) {
        int x = 0;
        while (x < 36) {
          if (!row[x]) {
            x++;
            continue;
          }
          final left = x;
          while (row[x]) {
            x++;
          }
          final index = last[(left, x)];
          final rect = Rect.fromLTRB(left / 36, y / 54, x / 36, (y + 1) / 54);
          if (index != null && result[index].bottom == rect.top) {
            result[index] = result[index].expandToInclude(rect);
          } else {
            last[(left, x)] = result.length;
            result.add(rect);
          }
        }
      }
      return result;
    },
  );

  static Future<DollRig> load() async {
    final bytes = await rootBundle.load('assets/classroom/atlas.png');
    final codec = await ui.instantiateImageCodec(
      bytes.buffer.asUint8List(bytes.offsetInBytes, bytes.lengthInBytes),
    );
    final frame = await codec.getNextFrame();
    codec.dispose();
    return DollRig(
      frame.image,
      jsonDecode(await rootBundle.loadString('assets/classroom/rig.json')),
    );
  }

  List<String> transition(String? from, String to) {
    if (from == null) return [];
    List<String> path(String key) {
      if (key == 'left' || key == 'right') key = 'down';
      final branch = branches.firstWhere((b) => b.contains(key));
      return branch.take(branch.indexOf(key) + 1).toList();
    }

    final a = path(from), b = path(to);
    while (a.length > 1 && b.length > 1 && a[1] == b[1]) {
      a.removeAt(0);
      b.removeAt(0);
    }
    final route = [...a.reversed, ...b.skip(1)];
    return route.length <= 2 ? [] : route.sublist(1, route.length - 1);
  }
}

typedef Outfit = ({
  int hair,
  int face,
  int shirt,
  int pants,
  int shoes,
  Details details,
});
typedef Details = ({
  int tint,
  int eyes,
  int size,
  int gap,
  int brow,
  int mouth,
  int cheeks,
  int glasses,
});

class Doll extends StatefulWidget {
  const Doll({
    super.key,
    required this.rig,
    required this.action,
    required this.outfit,
    this.onMask,
  });
  final DollRig rig;
  final String action;
  final Outfit outfit;
  final void Function(BuildContext, List<Rect>)? onMask;
  @override
  State<Doll> createState() => _DollState();
}

class _DollState extends State<Doll> {
  Timer? timer;
  late List frames;
  int index = 0, loop = 0;
  @override
  void initState() {
    super.initState();
    start(null);
  }

  @override
  void didUpdateWidget(Doll oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.action != oldWidget.action) start(frames[index][0]);
  }

  void start(String? from) {
    timer?.cancel();
    if (widget.action == 'portrait') {
      frames = [
        ['look', 0],
      ];
      index = loop = 0;
      return;
    }
    final List action = widget.rig.data['actions'][widget.action];
    final intro = widget.rig.transition(from, action[0][0]);
    frames = [
      for (final pose in intro) [pose, 130],
      ...action,
    ];
    loop = intro.length;
    index = 0;
    schedule();
  }

  void schedule() {
    if (index == frames.length - 1 &&
        ['completed', 'failed'].contains(widget.action)) {
      return;
    }
    timer = Timer(Duration(milliseconds: frames[index][1]), () {
      setState(() => index = index + 1 == frames.length ? loop : index + 1);
      schedule();
    });
  }

  @override
  void dispose() {
    timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final painter = DollPainter(
      widget.rig,
      widget.outfit,
      frames[index][0],
      frames[index].length > 2,
    );
    widget.onMask?.call(context, painter.mask);
    return RepaintBoundary(
      child: CustomPaint(painter: painter, size: Size.infinite),
    );
  }
}

class DollPainter extends CustomPainter {
  DollPainter(this.rig, this.skin, this.pose, this.blink);
  final DollRig rig;
  final Outfit skin;
  final String pose;
  final bool blink;
  late final mask = rig.mask(skin, pose, blink);
  Size? bounds;
  @override
  bool hitTest(Offset position) {
    final size = bounds;
    if (size == null) return false;
    final point = Offset(position.dx / size.width, position.dy / size.height);
    return mask.any((r) => r.contains(point));
  }

  @override
  void paint(Canvas canvas, Size size) {
    canvas.scale(size.width / 286, size.height / 429);
    final paint = Paint()..filterQuality = FilterQuality.medium;
    bounds = size;
    for (final rect in rig.layers(skin, pose, blink)) {
      final [x, y, w, h, l, t] = rect
          .take(6)
          .map((n) => (n as num).toDouble())
          .toList();
      canvas.drawImageRect(
        rig.image,
        Rect.fromLTWH(x, y, w, h),
        Rect.fromLTWH(l, t, w, h),
        paint,
      );
      if (identical(
        rect,
        rig.data['layers']['head/$pose/${skin.hair}/${skin.details.tint}'],
      )) {
        _features(canvas, rig, pose, skin, blink);
      }
    }
  }

  @override
  bool shouldRepaint(DollPainter old) {
    bounds = old.bounds;
    return old.pose != pose ||
        old.blink != blink ||
        old.skin != skin ||
        old.rig != rig;
  }
}
