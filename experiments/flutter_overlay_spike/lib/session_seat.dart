import 'package:flutter/material.dart';

const _paperDollAssetRoot = 'assets/paper_doll/generated';
const _paperDollCanvasSize = Size(1024, 1536);

enum SessionSeatPose { idle, working, waitingUser }

class SessionSeatStyle {
  const SessionSeatStyle({required this.hair});

  const SessionSeatStyle.brick() : this(hair: 'a');
  const SessionSeatStyle.oatmeal() : this(hair: 'b');

  final String hair;
}

class SessionSeat extends StatefulWidget {
  const SessionSeat({
    super.key,
    required this.pose,
    required this.label,
    this.style = const SessionSeatStyle.brick(),
  });

  final SessionSeatPose pose;
  final String label;
  final SessionSeatStyle style;

  @override
  State<SessionSeat> createState() => _SessionSeatState();
}

class _SessionSeatState extends State<SessionSeat> {
  @override
  Widget build(BuildContext context) {
    final waiting = widget.pose == SessionSeatPose.waitingUser;
    return RepaintBoundary(
      child: IgnorePointer(
        child: AspectRatio(
          aspectRatio: _paperDollCanvasSize.aspectRatio,
          child: FittedBox(
            fit: BoxFit.contain,
            child: SizedBox.fromSize(
              size: _paperDollCanvasSize,
              child: Stack(
                children: [
                  Positioned.fill(
                    child: Image.asset(
                      '$_paperDollAssetRoot/approved_doll_base.png',
                      fit: BoxFit.fill,
                      filterQuality: FilterQuality.medium,
                    ),
                  ),
                  _armLayer(waiting),
                  _LaptopStatusPanel(label: widget.label, waiting: waiting),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _armLayer(bool waiting) {
    return Positioned.fill(
      child: AnimatedSwitcher(
        duration: const Duration(milliseconds: 220),
        child: _PositionedArm(waiting: waiting, key: ValueKey(waiting)),
      ),
    );
  }
}

class _PositionedArm extends StatelessWidget {
  const _PositionedArm({required this.waiting, super.key});

  final bool waiting;

  @override
  Widget build(BuildContext context) {
    return Stack(
      key: Key(waiting ? 'raised-arm-layer' : 'desk-hands'),
      children: [
        Positioned(
          left: 145,
          top: 290,
          width: 250,
          height: 385,
          child: waiting
              ? Image.asset(
                  '$_paperDollAssetRoot/approved_arm_raised.png',
                  key: const Key('left-arm-raised'),
                  fit: BoxFit.fill,
                  filterQuality: FilterQuality.medium,
                )
              : Transform.scale(
                  scale: 0.55,
                  alignment: Alignment.bottomRight,
                  child: Transform.rotate(
                    angle: 3.49,
                    alignment: Alignment.bottomRight,
                    child: Image.asset(
                      '$_paperDollAssetRoot/approved_arm_raised.png',
                      fit: BoxFit.fill,
                      filterQuality: FilterQuality.medium,
                    ),
                  ),
                ),
        ),
      ],
    );
  }
}

class _LaptopStatusPanel extends StatelessWidget {
  const _LaptopStatusPanel({required this.label, required this.waiting});

  final String label;
  final bool waiting;

  @override
  Widget build(BuildContext context) {
    return Positioned(
      left: waiting ? 390 : 400,
      top: waiting ? 700 : 875,
      width: waiting ? 325 : 225,
      height: waiting ? 125 : 85,
      child: Center(
        child: Text(
          label,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          textAlign: TextAlign.center,
          style: const TextStyle(
            color: Color(0xFF3A2E29),
            fontSize: 32,
            fontWeight: FontWeight.w700,
            height: 1,
          ),
        ),
      ),
    );
  }
}
