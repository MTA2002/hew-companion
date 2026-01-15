import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hew_companion/ui/assess_screen.dart';

void main() {
  testWidgets('breath counter starts and counts taps', (tester) async {
    await tester.pumpWidget(const MaterialApp(home: Scaffold(body: BreathCounterDialog())));
    await tester.tap(find.text('Start'));
    await tester.pump();
    await tester.tap(find.text('0'));
    await tester.pump();
    expect(find.text('1'), findsOneWidget);
    // Timer.periodic outlives the test unless the widget is disposed.
    await tester.pumpWidget(const SizedBox());
  });
}
