import 'package:ai_1st_school_overlay/main.dart';
import 'package:ai_1st_school_overlay/session_seat.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('expanded mode keeps four session seats readable', (
    WidgetTester tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(300, 820));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    await tester.pumpWidget(
      const OverlayApp(
        initialMode: OverlayMode.expanded,
        initialAttentionCount: 4,
      ),
    );
    await tester.pump(const Duration(milliseconds: 250));

    expect(find.byType(StudentCard), findsNWidgets(4));
    expect(find.byType(SessionSeat), findsNWidgets(4));
    expect(find.byType(Scrollable), findsNothing);

    for (var index = 0; index < 4; index++) {
      final rect = tester.getRect(find.byKey(Key('student-session-$index')));
      expect(rect.top, greaterThanOrEqualTo(0));
      expect(rect.bottom, lessThanOrEqualTo(820));
    }

    final first = tester.getRect(find.byKey(const Key('student-session-0')));
    final second = tester.getRect(find.byKey(const Key('student-session-1')));
    expect(second.top - first.top, greaterThan(150));
    expect(second.top - first.top, lessThan(220));
  });

  testWidgets('mode switching changes which sessions are presented', (
    WidgetTester tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(300, 820));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    await tester.pumpWidget(
      const OverlayApp(
        initialMode: OverlayMode.expanded,
        initialAttentionCount: 3,
        showDebugControls: true,
      ),
    );
    await tester.pump(const Duration(milliseconds: 250));

    expect(find.byType(StudentCard), findsNWidgets(4));
    expect(find.byType(SessionSeat), findsNWidgets(4));

    await tester.tap(find.text('缩小'));
    await tester.pump(const Duration(milliseconds: 250));
    expect(find.byType(StudentCard), findsNWidgets(3));
    expect(find.byType(SessionSeat), findsNWidgets(3));

    await tester.tap(find.byKey(const Key('glow-edge')));
    await tester.pump(const Duration(milliseconds: 250));
    expect(find.byType(StudentCard), findsNWidgets(4));
  });

  testWidgets('clicking a student records the selected session', (
    WidgetTester tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(300, 820));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    await tester.pumpWidget(
      const OverlayApp(
        initialMode: OverlayMode.compact,
        initialAttentionCount: 4,
        showDebugControls: true,
      ),
    );
    await tester.pump(const Duration(milliseconds: 250));

    final student = tester.widget<GestureDetector>(
      find.byKey(const Key('student-session-3')),
    );
    student.onTap!();
    await tester.pump(const Duration(milliseconds: 250));

    expect(find.byKey(const Key('selected-session-3')), findsOneWidget);
  });

  testWidgets('all states compose the seated source-locked rig', (
    WidgetTester tester,
  ) async {
    for (final pose in SessionSeatPose.values) {
      await tester.pumpWidget(
        MaterialApp(
          home: Center(
            child: SizedBox(
              width: 160,
              height: 200,
              child: SessionSeat(pose: pose, label: 'OMP', skin: 'blue'),
            ),
          ),
        ),
      );
      await tester.pump(const Duration(milliseconds: 250));
      expect(find.byType(Image), findsNWidgets(2));
      expect(find.byKey(const Key('hidden-completion')), findsOneWidget);
      expect(find.byKey(const Key('source-visible')), findsOneWidget);
      expect(find.byKey(const Key('left-arm-raised')), findsNothing);
      expect(find.byKey(const Key('eyes-closed')), findsNothing);
    }
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();
  });

  testWidgets('cards select blue and olive skin assets by agent', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(
      const OverlayApp(
        initialMode: OverlayMode.expanded,
        initialAttentionCount: 2,
      ),
    );
    await tester.pump(const Duration(milliseconds: 250));
    final seats = tester
        .widgetList<SessionSeat>(find.byType(SessionSeat))
        .toList();
    expect(seats.first.skin, 'blue');
    expect(seats[1].skin, 'olive');
  });
}
