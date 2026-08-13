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
    await tester.pumpAndSettle();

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
    await tester.pumpAndSettle();

    expect(find.byType(StudentCard), findsNWidgets(4));
    expect(find.byType(SessionSeat), findsNWidgets(4));

    await tester.tap(find.text('缩小'));
    await tester.pumpAndSettle();
    expect(find.byType(StudentCard), findsNWidgets(3));
    expect(find.byType(SessionSeat), findsNWidgets(3));

    await tester.tap(find.byKey(const Key('glow-edge')));
    await tester.pumpAndSettle();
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
    await tester.pumpAndSettle();

    final student = tester.widget<GestureDetector>(
      find.byKey(const Key('student-session-3')),
    );
    student.onTap!();
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('selected-session-3')), findsOneWidget);
  });

  testWidgets('desk hands switch to one raised arm', (
    WidgetTester tester,
  ) async {
    Widget buildSeat(SessionSeatPose pose) {
      return MaterialApp(
        home: Center(
          child: SizedBox(
            width: 160,
            height: 200,
            child: SessionSeat(pose: pose, label: 'OMP'),
          ),
        ),
      );
    }

    await tester.pumpWidget(buildSeat(SessionSeatPose.working));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('desk-hands')), findsOneWidget);
    expect(find.byKey(const Key('left-arm-raised')), findsNothing);

    await tester.pumpWidget(buildSeat(SessionSeatPose.waitingUser));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('left-arm-raised')), findsOneWidget);
    expect(find.byKey(const Key('desk-hands')), findsNothing);
  });
}
