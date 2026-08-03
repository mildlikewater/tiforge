import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tiforge/main.dart';

void main() {
  testWidgets('App shell renders navigation bar', (WidgetTester tester) async {
    await tester.pumpWidget(const TiForgeApp());
    await tester.pumpAndSettle();

    expect(find.text('计算'), findsOneWidget);
    expect(find.text('设置'), findsOneWidget);
  });

  testWidgets('base beyond max side does not crash the card sliders',
      (WidgetTester tester) async {
    await tester.pumpWidget(const TiForgeApp());
    await tester.pumpAndSettle();

    // MatrixPanel text fields: 0 = side/diameter, 1 = weight, 2 = length.
    await tester.enterText(find.byType(TextField).at(0), '900');
    await tester.enterText(find.byType(TextField).at(2), '1000');
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    // The impossible upsetting operation falls back to K = 1.00.
    expect(find.text('K=1.00'), findsOneWidget);
  });
}
