import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';

const _paperDollAssetRoot = 'assets/paper_doll/reference_locked';
const _paperDollCanvasSize = Size(1024, 1536);

enum SessionSeatPose { idle, working, waitingUser, completed, failed }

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
    this.skin = 'olive',
  });

  final SessionSeatStyle style;
  final String skin;
  final SessionSeatPose pose;
  final String label;

  @override
  State<SessionSeat> createState() => _SessionSeatState();
}

class _SessionSeatState extends State<SessionSeat>
    with TickerProviderStateMixin {
  late final AnimationController _ambientController;
  late final AnimationController _blinkController;
  late final AnimationController _transitionController;
  late final Animation<double> _transition;
  Timer? _blinkTimer;

  @override
  void initState() {
    super.initState();
    _ambientController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1800),
    )..repeat(reverse: true);
    _blinkController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 120),
    );
    _transitionController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 220),
    );
    _transition = CurvedAnimation(
      parent: _transitionController,
      curve: Curves.easeOutCubic,
    );
    _scheduleBlink();
  }

  @override
  void didUpdateWidget(SessionSeat oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.pose != widget.pose) {
      _transitionController.forward(from: 0);
    }
  }

  void _scheduleBlink() {
    final wait = 2600 + math.Random().nextInt(2600);
    _blinkTimer = Timer(Duration(milliseconds: wait), () async {
      if (!mounted) return;
      if (widget.pose != SessionSeatPose.failed) {
        await _blinkController.forward(from: 0);
        if (mounted) await _blinkController.reverse();
      }
      if (mounted) _scheduleBlink();
    });
  }

  @override
  void dispose() {
    _blinkTimer?.cancel();
    _ambientController.dispose();
    _blinkController.dispose();
    _transitionController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return RepaintBoundary(
      child: IgnorePointer(
        child: AspectRatio(
          aspectRatio: _paperDollCanvasSize.aspectRatio,
          child: FittedBox(
            fit: BoxFit.contain,
            child: SizedBox.fromSize(
              size: _paperDollCanvasSize,
              child: AnimatedBuilder(
                animation: Listenable.merge([
                  _ambientController,
                  _blinkController,
                  _transitionController,
                ]),
                builder: (context, _) => _buildRig(),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildRig() {
    final waiting =
        widget.pose == SessionSeatPose.waitingUser ||
        widget.pose == SessionSeatPose.completed;
    final working = widget.pose == SessionSeatPose.working;
    final failed = widget.pose == SessionSeatPose.failed;
    final breath = math.sin(_ambientController.value * math.pi) * 3;
    final bob = working
        ? math.sin(_ambientController.value * math.pi * 2) * 5
        : breath;
    final failureDrop = failed ? 34.0 : 0.0;
    final failureAngle = failed ? 0.08 : 0.0;
    final transitionLift = (1 - _transition.value) * 8;

    return Stack(
      key: Key('rig-${widget.pose.name}'),
      children: [
        Transform.translate(
          offset: Offset(0, bob + failureDrop - transitionLift),
          child: Transform.rotate(
            angle: failureAngle,
            origin: const Offset(510, 493),
            child: _poseImage,
          ),
        ),
        _StatusPanel(label: widget.label, attention: waiting || failed),
      ],
    );
  }

  Widget get _poseImage => SizedBox.expand(
    child: Stack(
      fit: StackFit.expand,
      children: [
        _rigLayer('hidden', const Key('hidden-completion')),
        _rigLayer('source', const Key('source-visible')),
      ],
    ),
  );

  Widget _rigLayer(String name, Key key) => Image.asset(
    '$_paperDollAssetRoot/${widget.skin}/$name.png',
    key: key,
    fit: BoxFit.contain,
    filterQuality: FilterQuality.medium,
    gaplessPlayback: true,
  );
}

class _StatusPanel extends StatelessWidget {
  const _StatusPanel({required this.label, required this.attention});

  final String label;
  final bool attention;

  @override
  Widget build(BuildContext context) {
    return Positioned(
      left: 360,
      top: 958,
      width: 304,
      height: 96,
      child: Center(
        child: Text(
          label,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          textAlign: TextAlign.center,
          style: TextStyle(
            color: attention
                ? const Color(0xFF8A3F32)
                : const Color(0xFF3A2E29),
            fontSize: 32,
            fontWeight: FontWeight.w700,
            height: 1,
          ),
        ),
      ),
    );
  }
}
