import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:tiforge/main.dart';
import 'package:tiforge/models/forging_provider.dart';
import 'package:tiforge/widgets/drag_number_field.dart';
import 'package:tiforge/widgets/number_keypad.dart';

Future<void> _enterBase(WidgetTester tester) async {
  await tester.enterText(find.byType(TextField).at(0), '600');
  await tester.enterText(find.byType(TextField).at(2), '1000');
  await tester.pumpAndSettle();
}

Future<void> _addCard(WidgetTester tester) async {
  await tester.tap(find.text('新增一步'));
  await tester.pumpAndSettle();
}

Future<void> _typeOnKeypad(WidgetTester tester, String digits) async {
  for (final d in digits.split('')) {
    await tester.tap(
      find.descendant(of: find.byType(NumberKeypad), matching: find.text(d)),
    );
    await tester.pump();
  }
  await tester.tap(
    find.descendant(
      of: find.byType(NumberKeypad),
      matching: find.byIcon(Icons.check_rounded),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('App shell renders navigation bar', (WidgetTester tester) async {
    await tester.pumpWidget(const TiForgeApp());
    await tester.pumpAndSettle();

    expect(find.text('计算'), findsOneWidget);
    expect(find.text('设置'), findsOneWidget);
  });

  testWidgets('base input shows hint and add button works', (
    WidgetTester tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    await tester.pumpWidget(const TiForgeApp());
    await tester.pumpAndSettle();

    expect(find.text('请输入毛坯参数后开始计算'), findsOneWidget);

    await _enterBase(tester);

    expect(find.text('点击下方加号新增一步'), findsOneWidget);
    expect(find.text('新增一步'), findsOneWidget);

    await _addCard(tester);

    expect(find.text('-'), findsOneWidget);
    expect(find.text('K=1.00'), findsOneWidget);
    expect(find.text('600'), findsWidgets);
    expect(find.text('1000'), findsWidgets);
    expect(find.text('点击下方加号新增一步'), findsNothing);
  });

  testWidgets('card shape toggle switches side label', (
    WidgetTester tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    await tester.pumpWidget(const TiForgeApp());
    await tester.pumpAndSettle();
    await _enterBase(tester);
    await _addCard(tester);

    expect(find.text('边长'), findsOneWidget);

    final cardCircle = find.byIcon(Icons.circle_outlined).last;
    await tester.ensureVisible(cardCircle);
    await tester.pumpAndSettle();
    await tester.tap(cardCircle);
    await tester.pumpAndSettle();

    expect(find.text('直径'), findsWidgets);
    expect(find.text('边长'), findsNothing);
  });

  testWidgets('editing card side via keypad updates label and K', (
    WidgetTester tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    await tester.pumpWidget(const TiForgeApp());
    await tester.pumpAndSettle();
    await _enterBase(tester);
    await _addCard(tester);

    final sideField = find.byType(DragNumberField).first;
    await tester.ensureVisible(sideField);
    await tester.pumpAndSettle();
    await tester.tap(sideField);
    await tester.pumpAndSettle();

    // 700²=490000 > 毛坯 360000 → 镦，K=490000/360000≈1.36
    await _typeOnKeypad(tester, '700');

    expect(find.text('镦'), findsOneWidget);
    expect(find.text('K=1.36'), findsOneWidget);
    expect(find.text('735'), findsOneWidget); // 长度 3.6e8/490000
  });

  testWidgets('editing a card cascades to following cards', (
    WidgetTester tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    await tester.pumpWidget(const TiForgeApp());
    await tester.pumpAndSettle();
    await _enterBase(tester);
    await _addCard(tester);
    await _addCard(tester);
    await _addCard(tester);

    expect(find.text('-'), findsNWidgets(3));

    final sideField = find.byType(DragNumberField).first;
    await tester.ensureVisible(sideField);
    await tester.pumpAndSettle();
    await tester.tap(sideField);
    await tester.pumpAndSettle();
    await _typeOnKeypad(tester, '700');

    // 后续卡片按 1:1 比例级联：边长 700、长度 735
    expect(find.text('700'), findsNWidgets(3));
    expect(find.text('735'), findsNWidgets(3));
    expect(find.text('镦'), findsOneWidget);
  });

  testWidgets('swiping a card deletes it, can delete to zero', (
    WidgetTester tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    await tester.pumpWidget(const TiForgeApp());
    await tester.pumpAndSettle();
    await _enterBase(tester);
    await _addCard(tester);
    await _addCard(tester);

    expect(find.text('-'), findsNWidgets(2));

    // 左滑删除第一张
    await tester.drag(find.byType(Dismissible).first, const Offset(-400, 0));
    await tester.pumpAndSettle();
    expect(find.text('-'), findsOneWidget);

    // 右滑删除剩余一张
    await tester.drag(find.byType(Dismissible).first, const Offset(400, 0));
    await tester.pumpAndSettle();

    expect(find.byType(Dismissible), findsNothing);
    expect(find.text('点击下方加号新增一步'), findsOneWidget);
  });

  testWidgets('long press drag adjusts card value', (
    WidgetTester tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    await tester.pumpWidget(const TiForgeApp());
    await tester.pumpAndSettle();
    await _enterBase(tester);
    await _addCard(tester);

    final sideField = find.byType(DragNumberField).first;
    await tester.ensureVisible(sideField);
    await tester.pumpAndSettle();
    expect(
      find.descendant(of: sideField, matching: find.text('600')),
      findsOneWidget,
    );

    final gesture = await tester.startGesture(tester.getCenter(sideField));
    await tester.pump(const Duration(milliseconds: 800)); // 长按 0.7s 生效

    // 安全区：小幅滑动不应改变数值
    await gesture.moveBy(const Offset(0, 20));
    await tester.pump();
    expect(
      find.descendant(of: sideField, matching: find.text('600')),
      findsOneWidget,
    );

    // 继续下滑 80px（累计 100px）触发非线性调节：600 - 30 = 570
    await gesture.moveBy(const Offset(0, 80));
    await tester.pump();
    await gesture.up();
    await tester.pumpAndSettle();

    expect(
      find.descendant(of: sideField, matching: find.text('570')),
      findsOneWidget,
    );
  });

  testWidgets('long press weight unit toggles kg/g display', (
    WidgetTester tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    await tester.pumpWidget(const TiForgeApp());
    await tester.pumpAndSettle();

    await _enterBase(tester);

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

  testWidgets('unit toggle switches immediately while weight field focused', (
    WidgetTester tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    await tester.pumpWidget(const TiForgeApp());
    await tester.pumpAndSettle();

    await _enterBase(tester);

    // 让重量输入框保持焦点，模拟"刚输入完就长按切换单位"的场景
    final weightField = find.byType(TextField).at(1);
    await tester.tap(weightField);
    await tester.pump();

    await tester.longPress(find.text('kg'));
    await tester.pumpAndSettle();

    expect(find.text('g'), findsWidgets);
    expect(
      find.widgetWithText(TextField, '1 623 600'),
      findsOneWidget,
      reason: '重量框有焦点时切换单位也应立即刷新为克',
    );
  });

  testWidgets('tapping outside the input card removes focus', (
    WidgetTester tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    await tester.pumpWidget(const TiForgeApp());
    await tester.pumpAndSettle();

    await _enterBase(tester);

    final lengthField = find.byType(TextField).at(2);
    bool lengthFocused() {
      final editable = tester.widget<EditableText>(
        find.descendant(of: lengthField, matching: find.byType(EditableText)),
      );
      return editable.focusNode.hasFocus;
    }

    expect(lengthFocused(), isTrue, reason: '输入后焦点应停留在输入框');

    // 点击输入卡片之外的空白区域（AppBar 区域）
    await tester.tapAt(const Offset(200, 20));
    await tester.pump();

    expect(lengthFocused(), isFalse, reason: '点击空白处后焦点应消失');
  });

  testWidgets('alloy grade selection updates density and weight', (
    WidgetTester tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    await tester.pumpWidget(const TiForgeApp());
    await tester.pumpAndSettle();

    await _enterBase(tester);

    // 默认牌号 TA1 (4.51): 600*600*1000*4.51e-6 = 1623.6 kg
    expect(find.widgetWithText(TextField, '1624'), findsOneWidget);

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

  testWidgets('grade page can add and delete grades', (
    WidgetTester tester,
  ) async {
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
      find.descendant(of: tc19Row, matching: find.byIcon(Icons.delete_outline)),
    );
    await tester.pumpAndSettle();

    expect(find.text('TC19'), findsNothing);
  });

  testWidgets('click number opens custom keypad to edit', (
    WidgetTester tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    await tester.pumpWidget(const TiForgeApp());
    await tester.pumpAndSettle();
    await _enterBase(tester);
    await _addCard(tester);

    final sideField = find.byType(DragNumberField).first;
    await tester.ensureVisible(sideField);
    await tester.pumpAndSettle();

    // 标签与数值在小框内居中
    final boxRect = tester.getRect(sideField);
    final valueRect = tester.getRect(
      find.descendant(of: sideField, matching: find.text('600')),
    );
    expect((valueRect.center.dx - boxRect.center.dx).abs(), lessThan(3));

    await tester.tap(sideField);
    await tester.pumpAndSettle();

    // 自定义数字键盘弹出，原数字全部选中
    expect(find.byType(NumberKeypad), findsOneWidget);
    expect(
      find.descendant(
        of: sideField,
        matching: find.widgetWithText(TextField, '600'),
      ),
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
    expect(checkRect.width, closeTo((keypadRect.width - 22) * 2 / 3, 3));

    // 输入 7、0、0 -> 替换全选内容为 700
    await _typeOnKeypad(tester, '700');

    expect(
      find.descendant(
        of: find.byType(DragNumberField).first,
        matching: find.text('700'),
      ),
      findsOneWidget,
    );
    expect(find.byType(NumberKeypad), findsNothing);
  });

  testWidgets('tapping outside the keypad dismisses it', (
    WidgetTester tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    await tester.pumpWidget(const TiForgeApp());
    await tester.pumpAndSettle();
    await _enterBase(tester);
    await _addCard(tester);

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

  testWidgets('keypad taps give crisp haptic feedback', (
    WidgetTester tester,
  ) async {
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
    await _enterBase(tester);
    await _addCard(tester);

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
      haptics.any((c) => c.arguments == 'HapticFeedbackType.selectionClick'),
      isTrue,
    );
  });

  testWidgets('keypad red X clears value before confirm', (
    WidgetTester tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    await tester.pumpWidget(const TiForgeApp());
    await tester.pumpAndSettle();
    await _enterBase(tester);
    await _addCard(tester);

    final sideField = find.byType(DragNumberField).first;
    await tester.ensureVisible(sideField);
    await tester.pumpAndSettle();

    await tester.tap(sideField);
    await tester.pumpAndSettle();

    // 红圈叉号清空
    await tester.tap(find.byIcon(Icons.close));
    await tester.pump();
    expect(
      find.descendant(
        of: sideField,
        matching: find.widgetWithText(TextField, ''),
      ),
      findsOneWidget,
    );

    await _typeOnKeypad(tester, '750');

    expect(
      find.descendant(
        of: find.byType(DragNumberField).first,
        matching: find.text('750'),
      ),
      findsOneWidget,
    );
  });

  testWidgets('density field keeps focus while typing', (
    WidgetTester tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    await tester.pumpWidget(const TiForgeApp());
    await tester.pumpAndSettle();

    await tester.tap(find.text('设置'));
    await tester.pumpAndSettle();

    // 已删除的旧设置项不应再出现
    expect(find.text('K 值警告阈值'), findsNothing);
    expect(find.text('边长/直径限制'), findsNothing);

    final densityField = find.byType(TextField).first;
    await tester.tap(densityField);
    await tester.pump();

    bool densityFocused() {
      final editable = tester.widget<EditableText>(
        find.descendant(of: densityField, matching: find.byType(EditableText)),
      );
      return editable.focusNode.hasFocus;
    }

    await tester.enterText(densityField, '4.5');
    await tester.pump();
    expect(densityFocused(), isTrue, reason: '输入时不能失焦');

    await tester.enterText(densityField, '4.43');
    await tester.pump();
    expect(densityFocused(), isTrue, reason: '继续输入时不能失焦');
  });

  testWidgets('theme mode and theme color settings apply immediately', (
    WidgetTester tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    await tester.pumpWidget(const TiForgeApp());
    await tester.pumpAndSettle();

    await tester.tap(find.text('设置'));
    await tester.pumpAndSettle();

    // 默认浅色（测试环境系统亮度为浅色）
    expect(
      Theme.of(tester.element(find.text('计算'))).brightness,
      Brightness.light,
    );

    // 切换深色
    await tester.tap(find.text('深色'));
    await tester.pumpAndSettle();
    expect(
      Theme.of(tester.element(find.text('计算'))).brightness,
      Brightness.dark,
    );

    // 切回浅色
    await tester.tap(find.text('浅色'));
    await tester.pumpAndSettle();
    expect(
      Theme.of(tester.element(find.text('计算'))).brightness,
      Brightness.light,
    );

    // 选择主题色
    await tester.ensureVisible(find.text('红色'));
    await tester.tap(find.text('红色'));
    await tester.pumpAndSettle();

    final ctx = tester.element(find.text('设置'));
    final p = ctx.read<ForgingProvider>();
    expect(p.themeModeSetting, ThemeModeSetting.light);
    expect(p.themeColorName, '红色');
  });
}
