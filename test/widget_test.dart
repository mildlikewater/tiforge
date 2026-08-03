import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:tiforge/main.dart';
import 'package:tiforge/widgets/drag_number_field.dart';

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

  testWidgets('min side field keeps focus while typing or deleting',
      (WidgetTester tester) async {
    SharedPreferences.setMockInitialValues({});
    await tester.pumpWidget(const TiForgeApp());
    await tester.pumpAndSettle();

    // Calculation page: matrix side(0) weight(1) length(2),
    // then slider settings 最小(3) 最大(4), then card fields.
    final minField = find.byType(TextField).at(3);
    await tester.ensureVisible(minField);
    await tester.pumpAndSettle();
    await tester.tap(minField);
    await tester.pump();

    bool minFocused() {
      final editable = tester.widget<EditableText>(
        find.descendant(of: minField, matching: find.byType(EditableText)),
      );
      return editable.focusNode.hasFocus;
    }

    await tester.enterText(minField, '5');
    await tester.pump();
    expect(minFocused(), isTrue, reason: 'typing "5" must keep focus');

    await tester.enterText(minField, '50');
    await tester.pump();
    expect(minFocused(), isTrue, reason: 'typing "50" must keep focus');

    await tester.enterText(minField, '5');
    await tester.pump();
    expect(minFocused(), isTrue, reason: 'deleting back to "5" must keep focus');
  });

  testWidgets('shape toggles select the tapped side',
      (WidgetTester tester) async {
    SharedPreferences.setMockInitialValues({});
    await tester.pumpWidget(const TiForgeApp());
    await tester.pumpAndSettle();

    // MatrixPanel top-left toggle: tap circle -> base becomes round.
    await tester.tap(find.byIcon(Icons.circle_outlined).first);
    await tester.pumpAndSettle();
    expect(find.text('直径 mm'), findsOneWidget);

    // Tap square -> base becomes square again.
    await tester.tap(find.byIcon(Icons.square_outlined).first);
    await tester.pumpAndSettle();
    expect(find.text('边长 mm'), findsOneWidget);

    // Card mini toggle: tap card1's circle -> card1 becomes round.
    final card1Circle = find.byIcon(Icons.circle_outlined).at(1);
    await tester.ensureVisible(card1Circle);
    await tester.pumpAndSettle();
    await tester.tap(card1Circle);
    await tester.pumpAndSettle();
    expect(find.text('直径'), findsOneWidget);
  });

  testWidgets('alloy grade selection updates density and weight',
      (WidgetTester tester) async {
    SharedPreferences.setMockInitialValues({});
    await tester.pumpWidget(const TiForgeApp());
    await tester.pumpAndSettle();

    // Base 600x600 mm, length 1000 mm, weight passive.
    await tester.enterText(find.byType(TextField).at(0), '600');
    await tester.enterText(find.byType(TextField).at(2), '1000');
    await tester.pumpAndSettle();

    // Default grade 纯钛 (4.51): 600*600*1000*4.51e-6 = 1623.6 kg.
    expect(find.widgetWithText(TextField, '1624'), findsOneWidget);

    // Switch to TC4 (4.43) -> weight becomes 1594.8 kg.
    await tester.tap(find.byType(DropdownButton<String>));
    await tester.pumpAndSettle();
    await tester.tap(find.text('TC4 (Ti-6Al-4V)').last);
    await tester.pumpAndSettle();

    expect(find.text('4.43 g/cm³'), findsOneWidget);
    expect(find.widgetWithText(TextField, '1595'), findsOneWidget);
  });

  testWidgets('long press weight unit toggles kg/g display',
      (WidgetTester tester) async {
    SharedPreferences.setMockInitialValues({});
    await tester.pumpWidget(const TiForgeApp());
    await tester.pumpAndSettle();

    await tester.enterText(find.byType(TextField).at(0), '600');
    await tester.enterText(find.byType(TextField).at(2), '1000');
    await tester.pumpAndSettle();

    expect(find.widgetWithText(TextField, '1624'), findsOneWidget);

    await tester.longPress(find.text('kg'));
    await tester.pumpAndSettle();

    expect(find.text('g'), findsWidgets);
    expect(find.widgetWithText(TextField, '1623600'), findsOneWidget);

    // Toggle back to kg.
    await tester.longPress(find.text('g').first);
    await tester.pumpAndSettle();
    expect(find.widgetWithText(TextField, '1624'), findsOneWidget);
  });

  testWidgets('multi pass mode shows step cards and drag adjusts numbers',
      (WidgetTester tester) async {
    SharedPreferences.setMockInitialValues({});
    await tester.pumpWidget(const TiForgeApp());
    await tester.pumpAndSettle();

    await tester.enterText(find.byType(TextField).at(0), '600');
    await tester.enterText(find.byType(TextField).at(2), '1000');
    await tester.pumpAndSettle();

    await tester.tap(find.text('两墩两拔'));
    await tester.pumpAndSettle();

    expect(find.text('1 镦粗'), findsOneWidget);
    expect(find.text('2 拔长'), findsOneWidget);
    expect(find.text('3 镦粗'), findsOneWidget);
    expect(find.text('4 拔长'), findsOneWidget);

    // Step 1 (镦粗) side starts at the 800 max. Drag the number field down.
    final sideField = find.byType(DragNumberField).first;
    await tester.ensureVisible(sideField);
    await tester.pumpAndSettle();
    expect(
      find.descendant(of: sideField, matching: find.text('800')),
      findsOneWidget,
    );

    final gesture = await tester.startGesture(tester.getCenter(sideField));
    await tester.pump(const Duration(milliseconds: 800)); // 长按 0.7s 生效

    // 安全区：小幅滑动不应改变数值。
    await gesture.moveBy(const Offset(0, 20));
    await tester.pump();
    expect(
      find.descendant(of: sideField, matching: find.text('800')),
      findsOneWidget,
    );

    // 继续下滑 80px（累计 100px）触发非线性调节。
    await gesture.moveBy(const Offset(0, 80));
    await tester.pump();
    await gesture.up();
    await tester.pumpAndSettle();

    expect(
      find.descendant(of: sideField, matching: find.text('800')),
      findsNothing,
    );
  });
}
