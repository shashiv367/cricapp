import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sportbet/main.dart';

void main() {
  group('App smoke and counter behavior', () {
    testWidgets('increments counter across multiple taps', (tester) async {
      await tester.pumpWidget(const MyApp());
      await tester.pumpAndSettle();

      final counterText = find.byKey(const Key('counter_value'));
      final incrementButton = find.byKey(const Key('increment_button'));

      // Fallback if keys are not yet added to the widget:
      // final counterText = find.text('0');
      // final incrementButton = find.byIcon(Icons.add);

      expect(counterText, findsOneWidget);
      expect(find.text('1'), findsNothing);

      await tester.tap(incrementButton);
      await tester.pumpAndSettle();

      expect(find.text('1'), findsOneWidget);
      expect(find.text('0'), findsNothing);

      await tester.tap(incrementButton);
      await tester.pumpAndSettle();

      expect(find.text('2'), findsOneWidget);
    });
  });
}
