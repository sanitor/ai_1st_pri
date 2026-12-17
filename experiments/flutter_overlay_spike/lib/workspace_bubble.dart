import 'l10n/strings.dart';
import 'dart:math' as math;
import 'package:flutter/material.dart';

class ProjectPlate extends StatelessWidget {
  const ProjectPlate({
    super.key,
    required this.name,
    required this.active,
    required this.onTap,
  });
  final String name;
  final bool active;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) => GestureDetector(
    behavior: HitTestBehavior.opaque,
    onTap: onTap,
    child: Container(
      alignment: Alignment.center,
      padding: const EdgeInsets.symmetric(horizontal: 3),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(3),
        border: Border.all(color: const Color(0xff633c21), width: 1.2),
        color: active ? const Color(0xffffdf91) : const Color(0xfffff0c9),
        boxShadow: const [
          BoxShadow(color: Color(0x66452819), offset: Offset(0, 1)),
        ],
      ),
      child: FittedBox(
        fit: BoxFit.scaleDown,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 104),
          child: Text(
            name,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w700,
              color: Color(0xff462c19),
            ),
          ),
        ),
      ),
    ),
  );
}

class WorkspaceBubble extends StatelessWidget {
  const WorkspaceBubble({
    super.key,
    required this.project,
    required this.workspace,
    required this.count,
    required this.attentionCount,
    required this.attention,
    required this.detail,
    required this.summary,
  });
  final String project, workspace, detail;
  final String? summary;
  final int count, attentionCount;
  final bool attention;
  @override
  Widget build(BuildContext context) => CustomPaint(
    painter: _Paper(attention),
    child: Padding(
      padding: const EdgeInsets.fromLTRB(9, 3, 19, 3),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Flexible(
                child: Text(
                  project,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              if (count > 1) Text(Strings.of(context).members(count)),
              if (count > 1 && attentionCount > 0)
                Text(
                  Strings.of(context).attentionCount(attentionCount),
                  style: const TextStyle(color: Color(0xff94461c)),
                ),
            ],
          ),
          Text(
            workspace,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(fontSize: 11, color: Color(0xff805f42)),
          ),
          Text(
            detail,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(fontSize: 11, color: Color(0xff395774)),
          ),
          if (summary != null) ...[
            const SizedBox(height: 5),
            Text(
              summary!,
              maxLines: 4,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                fontSize: 12,
                height: 1.38,
                fontWeight: FontWeight.w500,
              ),
            ),
          ],
        ],
      ),
    ),
  );
}

class _Paper extends CustomPainter {
  _Paper(this.attention);
  final bool attention;
  Path outline(Size size) {
    final x = size.width - 12, y = size.height / 2, b = size.height - 2;
    return Path()
      ..moveTo(14, 2)
      ..lineTo(x - 12, 2)
      ..quadraticBezierTo(x, 2, x, 14)
      ..lineTo(x, y - 7)
      ..lineTo(x + 10, y)
      ..lineTo(x, y + 7)
      ..lineTo(x, b - 12)
      ..quadraticBezierTo(x, b, x - 12, b)
      ..lineTo(14, b)
      ..quadraticBezierTo(2, b, 2, b - 12)
      ..lineTo(2, 14)
      ..quadraticBezierTo(2, 2, 14, 2)
      ..close();
  }

  @override
  void paint(Canvas canvas, Size size) {
    final path = outline(size);
    canvas.drawShadow(path, const Color(0x663e2418), 2, false);
    canvas.drawPath(
      path,
      Paint()
        ..color = attention ? const Color(0xffffe8aa) : const Color(0xfffff6df),
    );
    canvas.save();
    canvas.clipPath(path);
    final pencil = Paint()
      ..strokeWidth = .8
      ..color = const Color(0x0e966637);
    final rng = math.Random(7);
    for (
      double x = -size.height;
      x < size.width;
      x += 2 + rng.nextDouble() * 2
    ) {
      canvas.drawLine(
        Offset(x, size.height),
        Offset(x + size.height, 0),
        pencil,
      );
    }
    canvas.restore();
    final edge = Paint()
      ..style = PaintingStyle.stroke
      ..strokeJoin = StrokeJoin.round
      ..strokeWidth = 2.1
      ..color = attention ? const Color(0xffb36c24) : const Color(0xff60402a);
    canvas.drawPath(path, edge);
  }

  @override
  bool shouldRepaint(_Paper old) => old.attention != attention;
}
