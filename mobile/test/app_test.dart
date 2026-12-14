import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hew_companion/data/local_db.dart';
import 'package:hew_companion/main.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// The Assess and Settings tabs never touch the database.
class _UnusedDb implements LocalDb {
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  testWidgets('app starts and keeps the assessment across tabs', (tester) async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    await tester.pumpWidget(HewCompanionApp(services: AppServices(_UnusedDb(), prefs)));
    expect(tester.takeException(), isNull);

    await tester.enterText(find.widgetWithText(TextField, 'Age (months)'), '24');
    await tester.tap(find.text('Settings'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Assess'));
    await tester.pumpAndSettle();
    expect(find.text('24'), findsOneWidget);
  });
}
