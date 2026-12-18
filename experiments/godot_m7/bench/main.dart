import 'dart:developer' show Timeline;
import 'dart:async';
import 'dart:io';
import 'dart:ui';
import 'package:flutter/widgets.dart';
import 'package:window_manager/window_manager.dart';
import 'doll.dart';

Future<void> main() async {
  final binding = WidgetsFlutterBinding.ensureInitialized();
  final count = int.parse(Platform.environment['M7_COUNT']!);
  final moving = Platform.environment['M7_MODE'] == 'write';
  await windowManager.ensureInitialized();
  await windowManager.waitUntilReadyToShow(
    const WindowOptions(
      size: Size(600, 360),
      center: true,
      titleBarStyle: TitleBarStyle.hidden,
      windowButtonVisibility: false,
      backgroundColor: Color(0x00000000),
      alwaysOnTop: true,
    ),
    () async {
      await windowManager.setIgnoreMouseEvents(true);
      await windowManager.show(inactive: true);
    },
  );
  final rig = await DollRig.load();
  final frames = <int>[];
  binding.addTimingsCallback((batch) {
    for (final frame in batch) {
      frames.add(frame.timestampInMicroseconds(FramePhase.vsyncStart));
    }
  });
  runApp(
    Directionality(
      textDirection: TextDirection.ltr,
      child: Stack(
        children: [
          for (var i = 0; i < count; i++)
            Positioned(
              left: (i % 5) * 120.0,
              top: (i ~/ 5) * 180.0,
              width: 120,
              height: 180,
              child: Doll(
                rig: rig,
                action: moving ? 'working' : 'portrait',
                outfit: (
                  hair: i % 2,
                  face: 0,
                  shirt: 0,
                  pants: 0,
                  shoes: 0,
                  details: (
                    tint: 0,
                    eyes: 0,
                    size: 0,
                    gap: 0,
                    brow: 0,
                    mouth: 0,
                    cheeks: 0,
                    glasses: 0,
                  ),
                ),
              ),
            ),
        ],
      ),
    ),
  );
  await Future<void>.delayed(const Duration(seconds: 2));
  final view = binding.platformDispatcher.views.first;
  stdout.writeln(
    'READY ${view.physicalSize.width.toInt()} ${view.physicalSize.height.toInt()}',
  );
  final start = Timeline.now;
  await Future<void>.delayed(const Duration(seconds: 6));
  final end = Timeline.now;
  stdout.writeln('END');
  await Future<void>.delayed(const Duration(milliseconds: 1300));
  stdout.writeln(
    'FRAMES ${frames.where((t) => t >= start && t < end).join(",")}',
  );
  await stdout.flush();
  exit(0);
}
