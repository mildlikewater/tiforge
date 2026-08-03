import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:tiforge/main.dart';
import 'package:tiforge/widgets/drag_number_field.dart';
import 'package:tiforge/widgets/number_keypad.dart';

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
    final step2Circle = find.byIcon(Icons.circle_outlined).last;
    await tester.ensureVisible(step2Circle);
    await tester.pumpAndSettle();
    await tester.tap(step2Circle);
    await tester.pumpAndSettle();
    expect(find.text('直径'), findsOneWidget);

    // 整块区域均可点击：点击方形侧同样可切回方形
    final step2Square = find.byIcon(Icons.square_outlined).last;
    await tester.ensureVisible(step2Square);
    await tester.pumpAndSettle();
    await tester.tap(step2Square);
    await tester.pumpAndSettle();
    expect(find.text('直径'), findsNothing);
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

    // 右上角显示当前牌号，点击弹出选择菜单
    expect(find.text('TA1'), findsOneWidget);
    final gradeText = tester.widget<Text>(find.text('TA1'));
    expect(gradeText.style?.fontSize, closeTo(22, 1));
    await tester.tap(find.text('TA1'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('TC4').last);
    await tester.pumpAndSettle();

    expect(find.text('TC4'), findsOneWidget);
    expect(find.widgetWithText(TextField, '1595'), findsOneWidget);
  });

  testWidgets('grade page can add and delete grades',
      (WidgetTester tester) async {
    SharedPreferences.setMockInitialValues({});
    await tester.pumpWidget(const TiForgeApp());
    await tester.pumpAndSettle();

    await tester.tap(find.text('设置'));
    await tester.pumpAndSettle();

    final gradeTile = find.text('牌号管理');
    await tester.dragUntilVisible(
      gradeTile,
      find.byType(ListView),
      const Offset(0, -200),
    );
    await tester.pumpAndSettle();
    await tester.tap(gradeTile);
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
    // 超过 4 位按 3 位分组显示
    expect(find.widgetWithText(TextField, '1 623 600'), findsOneWidget);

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

  testWidgets('click number opens custom keypad to edit',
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

    // 标签与数值在小框内居中
    final boxRect = tester.getRect(sideField);
    final valueRect = tester.getRect(
      find.descendant(of: sideField, matching: find.text('849')),
    );
    expect((valueRect.center.dx - boxRect.center.dx).abs(), lessThan(3));

    await tester.tap(sideField);
    await tester.pumpAndSettle();

    // 自定义数字键盘弹出，原数字全部选中
    expect(find.byType(NumberKeypad), findsOneWidget);
    expect(
      find.descendant(of: sideField, matching: find.widgetWithText(TextField, '849')),
      findsOneWidget,
    );

    // 计算器布局：数字从下往上增大；0 占 1 列、对号占 2 列
    final keypadRect = tester.getRect(find.byType(NumberKeypad));
    final zeroBtn = find
        .ancestor(
          of: find.descendant(
            of: find.byType(NumberKeypad),
            matching: find.text('0'),
          ),
          matching: find.byType(Material),
        )
        .first;
    final checkBtn = find
        .ancestor(
          of: find.descendant(
            of: find.byType(NumberKeypad),
            matching: find.byIcon(Icons.check_rounded),
          ),
          matching: find.byType(Material),
        )
        .first;
    final zeroRect = tester.getRect(zeroBtn);
    final checkRect = tester.getRect(checkBtn);
    expect(zeroRect.width, closeTo((keypadRect.width - 22) / 3, 3));
    expect(
      checkRect.width,
      closeTo((keypadRect.width - 22) * 2 / 3, 3),
    );

    // 输入 7、0、0 -> 替换全选内容为 700
    await tester.tap(
      find.descendant(of: find.byType(NumberKeypad), matching: find.text('7')),
    );
    await tester.tap(
      find.descendant(of: find.byType(NumberKeypad), matching: find.text('0')),
    );
    await tester.tap(
      find.descendant(of: find.byType(NumberKeypad), matching: find.text('0')),
    );
    await tester.pump();
    expect(
      find.descendant(of: sideField, matching: find.widgetWithText(TextField, '700')),
      findsOneWidget,
    );

    // 点击绿色对号收起键盘并提交
    await tester.tap(
      find.descendant(
        of: find.byType(NumberKeypad),
        matching: find.byIcon(Icons.check_rounded),
      ),
    );
    await tester.pumpAndSettle();

    expect(
      find.descendant(
        of: find.byType(DragNumberField).first,
        matching: find.text('700'),
      ),
      findsOneWidget,
    );
    expect(find.byType(NumberKeypad), findsNothing);
  });

  testWidgets('tapping outside the keypad dismisses it',
      (WidgetTester tester) async {
    SharedPreferences.setMockInitialValues({});
    await tester.pumpWidget(const TiForgeApp());
    await tester.pumpAndSettle();

    await tester.enterText(find.byType(TextField).at(0), '600');
    await tester.enterText(find.byType(TextField).at(2), '1000');
    await tester.pumpAndSettle();

    final first = find.byType(DragNumberField).first;
    await tester.ensureVisible(first);
    await tester.pumpAndSettle();
    await tester.tap(first);
    await tester.pumpAndSettle();
    expect(find.byType(NumberKeypad), findsOneWidget);

    // 点击键盘外的空白区域收起
    final kp = tester.getRect(find.byType(NumberKeypad));
    final outside = kp.top > 60
        ? Offset(kp.center.dx, 10)
        : Offset(kp.center.dx, 590);
    await tester.tapAt(outside);
    await tester.pumpAndSettle();

    expect(find.byType(NumberKeypad), findsNothing);
    expect(
      find.descendant(of: first, matching: find.byType(TextField)),
      findsNothing,
      reason: '编辑会话应已结束',
    );
  });

  testWidgets('keypad taps give crisp haptic feedback',
      (WidgetTester tester) async {
    SharedPreferences.setMockInitialValues({});
    final haptics = <MethodCall>[];
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.platform,
      (call) async {
        if (call.method == 'HapticFeedback.vibrate') haptics.add(call);
        return null;
      },
    );
    addTearDown(() {
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        null,
      );
    });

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

    haptics.clear();
    await tester.tap(
      find.descendant(of: find.byType(NumberKeypad), matching: find.text('7')),
    );
    await tester.pump();

    expect(haptics, isNotEmpty);
    expect(
      haptics.any(
        (c) => c.arguments == 'HapticFeedbackType.selectionClick',
      ),
      isTrue,
    );
  });

  testWidgets('keypad red X clears value before confirm',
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

    // 红圈叉号清空
    await tester.tap(find.byIcon(Icons.close));
    await tester.pump();
    expect(
      find.descendant(of: sideField, matching: find.widgetWithText(TextField, '')),
      findsOneWidget,
    );

    await tester.tap(
      find.descendant(of: find.byType(NumberKeypad), matching: find.text('7')),
    );
    await tester.tap(
      find.descendant(of: find.byType(NumberKeypad), matching: find.text('5')),
    );
    await tester.tap(
      find.descendant(of: find.byType(NumberKeypad), matching: find.text('0')),
    );
    await tester.pump();
    expect(
      find.descendant(of: sideField, matching: find.widgetWithText(TextField, '750')),
      findsOneWidget,
    );

    await tester.tap(
      find.descendant(
        of: find.byType(NumberKeypad),
        matching: find.byIcon(Icons.check_rounded),
      ),
    );
    await tester.pumpAndSettle();

    expect(
      find.descendant(
        of: find.byType(DragNumberField).first,
        matching: find.text('750'),
      ),
      findsOneWidget,
    );
  });
}
