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

  testWidgets('base input with auto bounds works without crash',
      (WidgetTester tester) async {
    SharedPreferences.setMockInitialValues({});
    await tester.pumpWidget(const TiForgeApp());
    await tester.pumpAndSettle();

    await tester.enterText(find.byType(TextField).at(0), '900');
    await tester.enterText(find.byType(TextField).at(2), '1000');
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    expect(find.text('1 镦粗'), findsOneWidget);
  });

  testWidgets('min side field keeps focus while typing or deleting',
      (WidgetTester tester) async {
    SharedPreferences.setMockInitialValues({});
    await tester.pumpWidget(const TiForgeApp());
    await tester.pumpAndSettle();

    await tester.tap(find.text('设置'));
    await tester.pumpAndSettle();

    // Settings page first TextField is the "最小值" input.
    final minField = find.byType(TextField).at(0);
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

    await tester.enterText(find.byType(TextField).at(0), '600');
    await tester.enterText(find.byType(TextField).at(2), '1000');
    await tester.pumpAndSettle();

    // MatrixPanel top-left toggle: tap circle -> base becomes round.
    await tester.tap(find.byIcon(Icons.circle_outlined).at(0));
    await tester.pumpAndSettle();
    expect(find.text('直径 mm'), findsOneWidget);

    await tester.tap(find.byIcon(Icons.square_outlined).at(0));
    await tester.pumpAndSettle();
    expect(find.text('边长 mm'), findsOneWidget);

    // Sequence step shape toggle: step 2 (拔长) -> round.
    final step2Circle = find.byIcon(Icons.circle_outlined).at(2);
    await tester.ensureVisible(step2Circle);
    await tester.pumpAndSettle();
    await tester.tap(step2Circle);
    await tester.pumpAndSettle();
    expect(find.text('直径'), findsOneWidget);
  });

  testWidgets('alloy grade selection updates density and weight',
      (WidgetTester tester) async {
    SharedPreferences.setMockInitialValues({});
    await tester.pumpWidget(const TiForgeApp());
    await tester.pumpAndSettle();

    await tester.enterText(find.byType(TextField).at(0), '600');
    await tester.enterText(find.byType(TextField).at(2), '1000');
    await tester.pumpAndSettle();

    // Default grade TA1 (4.51): 600*600*1000*4.51e-6 = 1623.6 kg.
    expect(find.widgetWithText(TextField, '1624'), findsOneWidget);

    // 右上角牌号选择器
    await tester.tap(find.byIcon(Icons.science_outlined));
    await tester.pumpAndSettle();
    await tester.tap(find.text('TC4').last);
    await tester.pumpAndSettle();

    expect(find.widgetWithText(TextField, '1595'), findsOneWidget);
  });

  testWidgets('settings grade management can add and delete grades',
      (WidgetTester tester) async {
    SharedPreferences.setMockInitialValues({});
    await tester.pumpWidget(const TiForgeApp());
    await tester.pumpAndSettle();

    await tester.tap(find.text('设置'));
    await tester.pumpAndSettle();

    final addBtn = find.text('添加牌号');
    await tester.dragUntilVisible(
      addBtn,
      find.byType(ListView),
      const Offset(0, -200),
    );
    await tester.pumpAndSettle();
    await tester.tap(addBtn);
    await tester.pumpAndSettle();

    final dialogFields = find.descendant(
      of: find.byType(AlertDialog),
      matching: find.byType(TextField),
    );
    await tester.enterText(dialogFields.at(0), 'TC19');
    await tester.enterText(dialogFields.at(1), '4.62');
    await tester.tap(find.text('确定'));
    await tester.pumpAndSettle();

    expect(find.text('TC19'), findsOneWidget);

    final tc19Row = find.widgetWithText(ListTile, 'TC19');
    await tester.tap(
      find.descendant(
        of: tc19Row,
        matching: find.byIcon(Icons.delete_outline),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('TC19'), findsNothing);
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

    await tester.longPress(find.text('g').first);
    await tester.pumpAndSettle();
    expect(find.widgetWithText(TextField, '1624'), findsOneWidget);
  });

  testWidgets('single mode uses unified step cards without sliders',
      (WidgetTester tester) async {
    SharedPreferences.setMockInitialValues({});
    await tester.pumpWidget(const TiForgeApp());
    await tester.pumpAndSettle();

    expect(find.text('单次镦拔'), findsOneWidget);

    await tester.enterText(find.byType(TextField).at(0), '600');
    await tester.enterText(find.byType(TextField).at(2), '1000');
    await tester.pumpAndSettle();

    expect(find.text('1 镦粗'), findsOneWidget);
    expect(find.text('2 拔长'), findsOneWidget);
    expect(find.byType(Slider), findsNothing);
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

    // Step 1 (镦粗) side = sqrt(720000) ≈ 848.5 -> shows "849".
    final sideField = find.byType(DragNumberField).first;
    await tester.ensureVisible(sideField);
    await tester.pumpAndSettle();
    expect(
      find.descendant(of: sideField, matching: find.text('849')),
      findsOneWidget,
    );

    final gesture = await tester.startGesture(tester.getCenter(sideField));
    await tester.pump(const Duration(milliseconds: 800)); // 长按 0.7s 生效

    // 安全区：小幅滑动不应改变数值。
    await gesture.moveBy(const Offset(0, 20));
    await tester.pump();
    expect(
      find.descendant(of: sideField, matching: find.text('849')),
      findsOneWidget,
    );

    // 继续下滑 80px（累计 100px）触发非线性调节：849 - 30 = 819。
    await gesture.moveBy(const Offset(0, 80));
    await tester.pump();
    await gesture.up();
    await tester.pumpAndSettle();

    expect(
      find.descendant(
        of: find.byType(DragNumberField).first,
        matching: find.text('819'),
      ),
      findsOneWidget,
    );
  });

  testWidgets('click number opens input dialog to edit',
      (WidgetTester tester) async {
    SharedPreferences.setMockInitialValues({});
    await tester.pumpWidget(const TiForgeApp());
    await tester.pumpAndSettle();

    await tester.enterText(find.byType(TextField).at(0), '600');
    await tester.enterText(find.byType(TextField).at(2), '1000');
    await tester.pumpAndSettle();

    final sideField = find.byType(DragNumberField).first;
    await tester.ensureVisible(sideField);
    await tester.pumpAndSettle();

    await tester.tap(sideField);
    await tester.pumpAndSettle();

    final dialogField = find.descendant(
      of: find.byType(AlertDialog),
      matching: find.byType(TextField),
    );
    expect(dialogField, findsOneWidget);
    await tester.enterText(dialogField, '700');
    await tester.tap(find.text('确定'));
    await tester.pumpAndSettle();

    expect(
      find.descendant(
        of: find.byType(DragNumberField).first,
        matching: find.text('700'),
      ),
      findsOneWidget,
    );
  });
}
