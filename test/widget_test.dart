import 'package:flutter_test/flutter_test.dart';

import 'package:milk_app/main.dart';

void main() {
  test('row is green only when the database has an entry for that date', () {
    expect(rowHasDatabaseEntry({'id': 1, 'entry_id': 42}), isTrue);
    expect(rowHasDatabaseEntry({'id': 1, 'entry_id': null}), isFalse);
  });

  testWidgets('home page shows Collection and Distribution', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(const MilkApp());
    await tester.pump();
    expect(find.text('Collection'), findsOneWidget);
    expect(find.text('Distribution'), findsOneWidget);
    expect(find.text('Customer Entry'), findsNothing);
    expect(find.byTooltip('Sign in with Google'), findsOneWidget);
  });

  testWidgets('Distribution opens the existing action screen', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(const MilkApp());
    await tester.pump();
    await tester.tap(find.text('Distribution'));
    await tester.pumpAndSettle();
    expect(find.text('Customer Entry'), findsOneWidget);
  });
}
