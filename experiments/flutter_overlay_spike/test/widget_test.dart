import 'package:ai_1st_school_overlay/main.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('compact mode keeps all attention students visible', (
    WidgetTester tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(300, 820));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    await tester.pumpWidget(
      const OverlayApp(
        initialMode: OverlayMode.compact,
        initialAttentionCount: 15,
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byType(StudentCard), findsNWidgets(15));
    expect(find.byType(Scrollable), findsNothing);

    for (var index = 0; index < 15; index++) {
      final rect = tester.getRect(find.byKey(Key('student-session-$index')));
      expect(rect.top, greaterThanOrEqualTo(0));
      expect(rect.bottom, lessThanOrEqualTo(820));
    }

    final first = tester.getRect(find.byKey(const Key('student-session-0')));
    final second = tester.getRect(find.byKey(const Key('student-session-1')));
    expect(second.top - first.top, greaterThan(0));
    expect(second.top - first.top, lessThan(72));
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
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byType(StudentCard), findsNWidgets(15));

    await tester.tap(find.text('缩小'));
    await tester.pumpAndSettle();
    expect(find.byType(StudentCard), findsNWidgets(3));

    await tester.tap(find.byKey(const Key('glow-edge')));
    await tester.pumpAndSettle();
    expect(find.byType(StudentCard), findsNWidgets(15));
  });

  testWidgets('clicking a student records the selected session', (
    WidgetTester tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(300, 820));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    await tester.pumpWidget(
      const OverlayApp(
        initialMode: OverlayMode.compact,
        initialAttentionCount: 15,
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('student-session-14')));
    await tester.pumpAndSettle();

    expect(find.text('已选择 session-14'), findsOneWidget);
  });
}
