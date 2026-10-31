import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:tiforge/main.dart';
import 'package:tiforge/pages/solver_page.dart';
import 'package:tiforge/models/billet_solver.dart';
import 'package:tiforge/models/calculation_scheme.dart';
import 'package:tiforge/models/forging_provider.dart';
import 'package:tiforge/models/solver_controller.dart';
import 'package:tiforge/widgets/drag_number_field.dart';
import 'package:tiforge/widgets/floating_nav_bar.dart';
import 'package:tiforge/widgets/matrix_panel.dart';
import 'package:tiforge/widgets/scheme_panel.dart';
import 'package:tiforge/widgets/sequence_panel.dart';
import 'package:tiforge/widgets/number_keypad.dart';
import 'package:tiforge/widgets/settings_widgets.dart';
import 'package:tiforge/widgets/shape_picker.dart';

Finder _matrixSideField() => find.descendant(
  of: find.byType(MatrixPanel),
  matching: find.widgetWithText(DragNumberField, '边长'),
);

Finder _matrixLengthField() => find.descendant(
  of: find.byType(MatrixPanel),
  matching: find.widgetWithText(DragNumberField, '长度'),
);

Finder _infoValue(String label, String value) => find.descendant(
  of: find.ancestor(of: find.text(label), matching: find.byType(Row)).first,
  matching: find.text(value),
);

Finder _cardSideField() => find.descendant(
  of: find.byType(SequencePanel),
  matching: find.widgetWithText(DragNumberField, '边长'),
).first;

Future<void> _tapKeypadDigits(WidgetTester tester, String digits) async {
  for (final d in digits.split('')) {
    await tester.tap(
      find.descendant(of: find.byType(NumberKeypad), matching: find.text(d)),
    );
    await tester.pump();
  }
}

Future<void> _tapKeypadBackspace(WidgetTester tester) async {
  await tester.tap(
    find.descendant(
      of: find.byType(NumberKeypad),
      matching: find.byIcon(Icons.arrow_back),
    ),
  );
  await tester.pump();
}

Future<void> _typeOnKeypad(WidgetTester tester, String digits) async {
  await _tapKeypadDigits(tester, digits);
  await tester.tap(
    find.descendant(
      of: find.byType(NumberKeypad),
      matching: find.byIcon(Icons.check_rounded),
    ),
  );
  await tester.pumpAndSettle();
}

Future<void> _editField(
  WidgetTester tester,
  Finder field,
  String digits,
) async {
  await tester.ensureVisible(field);
  await tester.pumpAndSettle();
  await tester.tap(field);
  await tester.pumpAndSettle();
  await _typeOnKeypad(tester, digits);
}

Future<void> _enterBase(WidgetTester tester) async {
  await _editField(tester, _matrixSideField(), '600');
  await _editField(tester, _matrixLengthField(), '1000');
}

Future<void> _addCard(WidgetTester tester) async {
  final button = find.text('新增一步');
  await tester.ensureVisible(button);
  await tester.pumpAndSettle();
  await tester.tap(button);
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('App shell renders navigation bar', (WidgetTester tester) async {
    await tester.pumpWidget(const TiForgeApp());
    await tester.pumpAndSettle();

    expect(find.byType(FloatingNavBar), findsOneWidget);
    expect(find.text('计算'), findsOneWidget);
    expect(find.text('设置'), findsOneWidget);

    // 胶囊宽度 = 屏幕宽 × 比例，且水平居中（屏幕宽 800）
    final capsule = tester.getRect(find.byKey(FloatingNavBar.capsuleKey));
    expect(
      capsule.width,
      closeTo(800 * FloatingNavBar.capsuleWidthRatio, 1),
    );
    expect(capsule.center.dx, closeTo(400, 1));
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
    expect(find.text('变形量'), findsOneWidget);
    expect(_infoValue('变形量', '0%'), findsOneWidget);
    expect(find.text('高径比'), findsOneWidget);
    expect(_infoValue('高径比', '1.67'), findsOneWidget); // 1000 / 边长 600
    expect(find.text('600'), findsWidgets);
    expect(find.text('1000'), findsWidgets);
    expect(find.text('点击下方加号新增一步'), findsNothing);
  });

  testWidgets('matrix cells use custom keypad input', (
    WidgetTester tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    await tester.pumpWidget(const TiForgeApp());
    await tester.pumpAndSettle();

    // 点击边长格子弹出自带小键盘
    await tester.tap(_matrixSideField());
    await tester.pumpAndSettle();
    expect(find.byType(NumberKeypad), findsOneWidget);
    await _typeOnKeypad(tester, '500');

    await _editField(tester, _matrixLengthField(), '800');

    expect(find.text('500'), findsOneWidget);
    expect(find.text('800'), findsOneWidget);
    expect(find.text('方坯 500 × 800 mm'), findsOneWidget);
    expect(find.text('毛坯'), findsOneWidget);
  });

  testWidgets('card shape picker switches to circle', (
    WidgetTester tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    await tester.pumpWidget(const TiForgeApp());
    await tester.pumpAndSettle();
    await _enterBase(tester);
    await _addCard(tester);

    expect(
      find.descendant(of: find.byType(SequencePanel), matching: find.text('边长')),
      findsOneWidget,
    );

    final shapeButton = find.byType(StepShapeButton);
    await tester.ensureVisible(shapeButton);
    await tester.pumpAndSettle();
    await tester.tap(shapeButton);
    await tester.pumpAndSettle();

    // 2 行 3 列：5 种形状 + 右下角预留空白
    expect(find.text('方坯'), findsOneWidget);
    expect(find.text('圆坯'), findsOneWidget);
    expect(find.text('板坯'), findsOneWidget);
    expect(find.text('环/管'), findsOneWidget);
    expect(find.text('台阶'), findsOneWidget);

    await tester.tap(find.text('圆坯'));
    await tester.pumpAndSettle();

    expect(find.text('方坯'), findsNothing);
    expect(
      find.descendant(of: find.byType(SequencePanel), matching: find.text('直径')),
      findsOneWidget,
    );
    expect(
      find.descendant(of: find.byType(SequencePanel), matching: find.text('边长')),
      findsNothing,
    );
  });

  testWidgets('plate card shows 3 params and no deformation info', (
    WidgetTester tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    await tester.pumpWidget(const TiForgeApp());
    await tester.pumpAndSettle();
    await _enterBase(tester);
    await _addCard(tester);

    final shapeButton = find.byType(StepShapeButton);
    await tester.ensureVisible(shapeButton);
    await tester.pumpAndSettle();
    await tester.tap(shapeButton);
    await tester.pumpAndSettle();
    await tester.tap(find.text('板坯'));
    await tester.pumpAndSettle();

    expect(find.text('长'), findsOneWidget);
    expect(find.text('宽'), findsOneWidget);
    expect(find.text('高'), findsOneWidget);
    expect(find.textContaining('变形'), findsNothing);
    expect(find.textContaining('高径比'), findsNothing);
    expect(find.text('镦'), findsNothing);
    expect(find.text('拔'), findsNothing);
  });

  testWidgets('stepped card shows 4 params', (WidgetTester tester) async {
    SharedPreferences.setMockInitialValues({});
    await tester.pumpWidget(const TiForgeApp());
    await tester.pumpAndSettle();
    await _enterBase(tester);
    await _addCard(tester);

    final shapeButton = find.byType(StepShapeButton);
    await tester.ensureVisible(shapeButton);
    await tester.pumpAndSettle();
    await tester.tap(shapeButton);
    await tester.pumpAndSettle();
    await tester.tap(find.text('台阶'));
    await tester.pumpAndSettle();

    expect(find.text('直径1'), findsOneWidget);
    expect(find.text('长度1'), findsOneWidget);
    expect(find.text('直径2'), findsOneWidget);
    expect(find.text('长度2'), findsOneWidget);
    expect(find.textContaining('变形'), findsNothing);
  });

  testWidgets('square card after a finished shape shows "-" deformation', (
    WidgetTester tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    await tester.pumpWidget(const TiForgeApp());
    await tester.pumpAndSettle();
    await _enterBase(tester); // 600 × 1000
    await _addCard(tester);

    // 第一张卡改为板坯
    await tester.tap(find.byType(StepShapeButton));
    await tester.pumpAndSettle();
    await tester.tap(find.text('板坯'));
    await tester.pumpAndSettle();
    expect(find.textContaining('变形'), findsNothing);

    // 再新增一张（复制板坯）并改回方坯
    await _addCard(tester);
    await tester.tap(find.byType(StepShapeButton).last);
    await tester.pumpAndSettle();
    await tester.tap(find.text('方坯'));
    await tester.pumpAndSettle();

    expect(find.text('变形量'), findsOneWidget);
    expect(_infoValue('变形量', '-'), findsOneWidget);
    expect(find.text('高径比'), findsOneWidget);
    expect(_infoValue('高径比', '1.67'), findsOneWidget);
    expect(find.text('-'), findsNWidgets(2)); // 变形量占位 + 镦/拔占位
  });

  testWidgets('narrow screen renders stepped card without overflow', (
    WidgetTester tester,
  ) async {
    tester.view.physicalSize = const Size(360, 740);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    SharedPreferences.setMockInitialValues({
      'baseSide': 600.0,
      'baseLength': 1000.0,
      'baseWeight': 1623.6,
      'baseShape': 'square',
      'seqSteps': jsonEncode([
        {
          's': 'square',
          'v': [600.0, 1000.0],
          'o': [0, 1],
        },
        {
          's': 'stepped',
          'v': [677.03, 500.0, 677.03, 500.0],
          'o': [0, 1, 2, 3],
        },
        {
          's': 'plate',
          'v': [1000.0, 848.53, 424.26],
          'o': [0, 1, 2],
        },
        {
          's': 'ring',
          'v': [507.8, 846.3, 1000.0],
          'o': [0, 1, 2],
        },
      ]),
    });
    await tester.pumpWidget(const TiForgeApp());
    await tester.pumpAndSettle();

    expect(find.text('直径1'), findsOneWidget);
    expect(find.text('长'), findsOneWidget);
    expect(find.text('外径'), findsOneWidget);

    // 方坯卡右侧三行信息在 360 宽下完整显示、无溢出
    expect(find.text('变形量'), findsOneWidget);
    expect(find.text('高径比'), findsOneWidget);
    expect(find.text('损耗量'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('tapping outside the shape picker dismisses it', (
    WidgetTester tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    await tester.pumpWidget(const TiForgeApp());
    await tester.pumpAndSettle();
    await _enterBase(tester);
    await _addCard(tester);

    await tester.tap(find.byType(StepShapeButton));
    await tester.pumpAndSettle();
    expect(find.text('板坯'), findsOneWidget);

    await tester.tapAt(const Offset(10, 10));
    await tester.pumpAndSettle();
    expect(find.text('板坯'), findsNothing);
  });

  testWidgets('shape picker flips above when there is no room below', (
    WidgetTester tester,
  ) async {
    tester.view.physicalSize = const Size(420, 560);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    SharedPreferences.setMockInitialValues({});
    await tester.pumpWidget(const TiForgeApp());
    await tester.pumpAndSettle();
    await _enterBase(tester);
    await _addCard(tester);
    await _addCard(tester);

    final shapeButton = find.byType(StepShapeButton).last;
    await tester.ensureVisible(shapeButton);
    await tester.pumpAndSettle();
    final anchor = tester.getRect(shapeButton);
    await tester.tap(shapeButton);
    await tester.pumpAndSettle();

    final popup = tester.getRect(
      find.ancestor(of: find.text('方坯'), matching: find.byType(Material)).first,
    );
    expect(popup.bottom, lessThanOrEqualTo(anchor.top));
    expect(popup.top, greaterThanOrEqualTo(0));
    expect(popup.right, lessThanOrEqualTo(420));
  });

  testWidgets('editing card side via keypad updates label and K', (
    WidgetTester tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    await tester.pumpWidget(const TiForgeApp());
    await tester.pumpAndSettle();
    await _enterBase(tester);
    await _addCard(tester);

    final sideField = _cardSideField();
    await tester.ensureVisible(sideField);
    await tester.pumpAndSettle();
    await tester.tap(sideField);
    await tester.pumpAndSettle();

    // 700²=490000 > 毛坯 360000 → 镦，锻造惯例按高度压缩 (1000-734.69)/1000≈27%
    await _typeOnKeypad(tester, '700');

    expect(find.text('镦'), findsOneWidget);
    expect(_infoValue('变形量', '27%'), findsOneWidget);
    expect(_infoValue('高径比', '1.05'), findsOneWidget); // 734.69 / 边长 700
    expect(find.text('735'), findsOneWidget); // 长度 3.6e8/490000
  });

  testWidgets('undo and redo buttons revert and restore edits', (
    WidgetTester tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    await tester.pumpWidget(const TiForgeApp());
    await tester.pumpAndSettle();

    // 无毛坯参数时序列面板不渲染，撤销/重做按钮不存在
    expect(find.byIcon(Icons.undo), findsNothing);
    expect(find.byIcon(Icons.redo), findsNothing);

    await _enterBase(tester);
    await _addCard(tester);

    final sideField = _cardSideField();
    await tester.ensureVisible(sideField);
    await tester.pumpAndSettle();
    await tester.tap(sideField);
    await tester.pumpAndSettle();
    await _typeOnKeypad(tester, '700');
    expect(
      find.descendant(of: _cardSideField(), matching: find.text('700')),
      findsOneWidget,
    );

    await tester.ensureVisible(find.byIcon(Icons.undo));
    await tester.pumpAndSettle();
    await tester.tap(find.byIcon(Icons.undo));
    await tester.pumpAndSettle();
    expect(
      find.descendant(of: _cardSideField(), matching: find.text('600')),
      findsOneWidget,
    );

    await tester.tap(find.byIcon(Icons.redo));
    await tester.pumpAndSettle();
    expect(
      find.descendant(of: _cardSideField(), matching: find.text('700')),
      findsOneWidget,
    );
  });

  testWidgets('deformation mode and aspect ratio settings apply to cards', (
    WidgetTester tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    await tester.pumpWidget(const TiForgeApp());
    await tester.pumpAndSettle();

    // 方坯 150×150、长度 300，镦粗到边长 180
    await _editField(tester, _matrixSideField(), '150');
    await _editField(tester, _matrixLengthField(), '300');
    await _addCard(tester);

    final sideField = _cardSideField();
    await tester.ensureVisible(sideField);
    await tester.pumpAndSettle();
    await tester.tap(sideField);
    await tester.pumpAndSettle();
    await _typeOnKeypad(tester, '180');

    // 默认：锻造惯例 31%、边长 1.16
    expect(_infoValue('变形量', '31%'), findsOneWidget);
    expect(_infoValue('高径比', '1.16'), findsOneWidget);

    // 设置页切换为：截面变化率 + 等效直径
    await tester.tap(find.text('设置'));
    await tester.pumpAndSettle();
    await tester.dragUntilVisible(
      find.text('截面变化率'),
      find.byType(ListView),
      const Offset(0, -150),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('截面变化率'));
    await tester.pumpAndSettle();
    await tester.dragUntilVisible(
      find.text('等效直径'),
      find.byType(ListView),
      const Offset(0, -150),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('等效直径'));
    await tester.pumpAndSettle();

    // 回到计算页：截面变化率 44%，等效直径 208.33/203.09→1.03
    await tester.tap(find.text('计算'));
    await tester.pumpAndSettle();
    expect(_infoValue('变形量', '44%'), findsOneWidget);
    expect(_infoValue('高径比', '1.03'), findsOneWidget);
  });

  testWidgets('scheme drawer saves, auto-updates and loads schemes', (
    WidgetTester tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    await tester.pumpWidget(const TiForgeApp());
    await tester.pumpAndSettle();
    await _enterBase(tester); // 方坯 600×1000

    // 没有当前方案时头部显示“未命名方案”
    expect(find.text('未命名方案'), findsOneWidget);

    // 左上角书签按钮打开抽屉
    await tester.tap(find.byTooltip('计算方案'));
    await tester.pumpAndSettle();
    expect(find.textContaining('暂无方案'), findsOneWidget);

    // 保存当前为新方案 → 抽屉自动关闭，头部显示当前方案名
    await tester.tap(find.byIcon(Icons.save_outlined));
    await tester.pumpAndSettle();
    expect(find.text('保存当前'), findsNothing);
    expect(find.text('方案 1'), findsOneWidget);

    // 重新打开，看到“方案 1”
    await tester.tap(find.byTooltip('计算方案'));
    await tester.pumpAndSettle();
    final panel = find.byType(SchemePanel);
    expect(
      find.descendant(of: panel, matching: find.text('方案 1')),
      findsOneWidget,
    );
    expect(find.textContaining('600×1000'), findsOneWidget);

    // 关闭抽屉（点遮罩）
    await tester.tapAt(const Offset(700, 300));
    await tester.pumpAndSettle();

    // 修改边长 600→500：实时写回方案 1（列表副标题更新为 500×1000）
    await _editField(tester, _matrixSideField(), '500');
    await tester.tap(find.byTooltip('计算方案'));
    await tester.pumpAndSettle();
    expect(find.textContaining('500×1000'), findsOneWidget);

    // 载入方案 1：恢复 500 并成为当前方案
    await tester.tap(
      find.descendant(of: panel, matching: find.text('方案 1')),
    );
    await tester.pumpAndSettle();
    expect(find.text('500'), findsWidgets);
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

    final sideField = _cardSideField();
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

    final sideField = _cardSideField();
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

    expect(find.text('1624'), findsOneWidget);

    await tester.longPress(find.text('kg'));
    await tester.pumpAndSettle();

    expect(find.text('g'), findsWidgets);
    // 超过 4 位按 3 位分组显示
    expect(find.text('1 623 600'), findsOneWidget);

    await tester.longPress(find.text('g').first);
    await tester.pumpAndSettle();
    expect(find.text('1624'), findsOneWidget);
  });

  testWidgets('unit toggle updates weight display immediately', (
    WidgetTester tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    await tester.pumpWidget(const TiForgeApp());
    await tester.pumpAndSettle();

    await _enterBase(tester);

    await tester.longPress(find.text('kg'));
    await tester.pumpAndSettle();

    expect(find.text('g'), findsWidgets);
    expect(find.text('1 623 600'), findsOneWidget, reason: '长按切换单位后重量应立即按克显示');
  });

  testWidgets('alloy grade selection updates density and weight', (
    WidgetTester tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    await tester.pumpWidget(const TiForgeApp());
    await tester.pumpAndSettle();

    await _enterBase(tester);

    // 默认牌号 TA1 (4.51): 600*600*1000*4.51e-6 = 1623.6 kg
    expect(find.text('1624'), findsOneWidget);

    expect(find.text('TA1'), findsOneWidget);
    final gradeText = tester.widget<Text>(find.text('TA1'));
    expect(gradeText.style?.fontSize, closeTo(18, 1));
    await tester.tap(find.text('TA1'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('TC4').last);
    await tester.pumpAndSettle();

    expect(find.text('TC4'), findsOneWidget);
    expect(find.text('1595'), findsOneWidget);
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

    final tc19Row = find.ancestor(
      of: find.text('TC19'),
      matching: find.byType(InkWell),
    );
    await tester.tap(
      find.descendant(
        of: tc19Row.first,
        matching: find.byIcon(Icons.delete_outline),
      ),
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

    final sideField = _cardSideField();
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

    // 默认精度 1mm：4 行键盘（数字 + 0/退格/对号），没有小数点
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
    final backspaceBtn = find
        .ancestor(
          of: find.descendant(
            of: find.byType(NumberKeypad),
            matching: find.byIcon(Icons.arrow_back),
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
    final backspaceRect = tester.getRect(backspaceBtn);
    final checkRect = tester.getRect(checkBtn);
    final nineBtn = find
        .ancestor(
          of: find.descendant(
            of: find.byType(NumberKeypad),
            matching: find.text('9'),
          ),
          matching: find.byType(Material),
        )
        .first;
    final nineRect = tester.getRect(nineBtn);
    // 内边距 8×2 + 两个 6 的间隔，剩余宽度三等分
    final cellWidth = (keypadRect.width - 28) / 3;
    expect(zeroRect.width, closeTo(cellWidth, 3));
    expect(backspaceRect.width, closeTo(cellWidth, 3));
    expect(checkRect.width, closeTo(cellWidth, 3));
    // 各格与数字行同高
    expect(zeroRect.height, closeTo(nineRect.height, 1));
    expect(backspaceRect.height, closeTo(nineRect.height, 1));
    expect(checkRect.height, closeTo(nineRect.height, 1));
    // 底部一行从左到右：0 / 退格 / 对号
    expect(checkRect.top, closeTo(zeroRect.top, 1));
    expect(zeroRect.right, lessThanOrEqualTo(backspaceRect.left));
    expect(backspaceRect.right, lessThanOrEqualTo(checkRect.left));
    expect(
      find.descendant(
        of: find.byType(NumberKeypad),
        matching: find.text('.'),
      ),
      findsNothing,
    );

    // 输入 7、0、0 -> 替换全选内容为 700
    await _typeOnKeypad(tester, '700');

    expect(
      find.descendant(of: _cardSideField(), matching: find.text('700')),
      findsOneWidget,
    );
    expect(find.byType(NumberKeypad), findsNothing);
  });

  testWidgets('keypad backspace deletes digits', (WidgetTester tester) async {
    SharedPreferences.setMockInitialValues({});
    await tester.pumpWidget(const TiForgeApp());
    await tester.pumpAndSettle();
    await _enterBase(tester);
    await _addCard(tester);

    final sideField = _cardSideField();
    await tester.ensureVisible(sideField);
    await tester.pumpAndSettle();
    await tester.tap(sideField);
    await tester.pumpAndSettle();

    // 打开时全部选中：退格清空
    await _tapKeypadBackspace(tester);
    expect(
      find.descendant(
        of: sideField,
        matching: find.widgetWithText(TextField, ''),
      ),
      findsOneWidget,
    );

    // 空文本再退格不报错，保持为空
    await _tapKeypadBackspace(tester);
    expect(
      find.descendant(
        of: sideField,
        matching: find.widgetWithText(TextField, ''),
      ),
      findsOneWidget,
    );

    // 输入 750 后退格一次 → 75，确认后写入卡片
    await _tapKeypadDigits(tester, '750');
    await _tapKeypadBackspace(tester);
    expect(
      find.descendant(
        of: sideField,
        matching: find.widgetWithText(TextField, '75'),
      ),
      findsOneWidget,
    );
    await tester.tap(
      find.descendant(
        of: find.byType(NumberKeypad),
        matching: find.byIcon(Icons.check_rounded),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byType(NumberKeypad), findsNothing);
    expect(
      find.descendant(of: _cardSideField(), matching: find.text('75')),
      findsOneWidget,
    );
  });

  testWidgets('tapping outside the keypad dismisses it', (
    WidgetTester tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    await tester.pumpWidget(const TiForgeApp());
    await tester.pumpAndSettle();
    await _enterBase(tester);
    await _addCard(tester);

    final first = _cardSideField();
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

    final sideField = _cardSideField();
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

    final sideField = _cardSideField();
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
      find.descendant(of: _cardSideField(), matching: find.text('750')),
      findsOneWidget,
    );
  });

  testWidgets('theme mode and theme color settings apply immediately', (
    WidgetTester tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    await tester.pumpWidget(const TiForgeApp());
    await tester.pumpAndSettle();

    await tester.tap(find.text('设置'));
    await tester.pumpAndSettle();

    // 深色模式入口暂时隐藏，界面固定浅色
    expect(find.text('主题模式'), findsNothing);
    expect(find.text('深色'), findsNothing);
    expect(
      Theme.of(tester.element(find.byType(ListView))).brightness,
      Brightness.light,
    );

    final before = Theme.of(tester.element(find.byType(ListView))).colorScheme.primary;

    // 选择主题色后立即生效
    await tester.ensureVisible(find.text('红色'));
    await tester.tap(find.text('红色'));
    await tester.pumpAndSettle();

    final ctx = tester.element(find.byType(ListView));
    final p = ctx.read<ForgingProvider>();
    expect(p.themeColorName, '红色');
    expect(
      Theme.of(tester.element(find.byType(ListView))).colorScheme.primary,
      isNot(equals(before)),
    );
    expect(
      Theme.of(tester.element(find.byType(ListView))).brightness,
      Brightness.light,
    );
  });

  testWidgets('animation switch zeroes page transition duration', (
    WidgetTester tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    await tester.pumpWidget(const TiForgeApp());
    await tester.pumpAndSettle();

    expect(
      tester.widget<AnimatedSwitcher>(find.byType(AnimatedSwitcher)).duration,
      const Duration(milliseconds: 400),
    );

    await tester.tap(find.text('设置'));
    await tester.pumpAndSettle();
    await tester.dragUntilVisible(
      find.text('界面动画'),
      find.byType(ListView),
      const Offset(0, -150),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byType(Switch).first);
    await tester.pumpAndSettle();

    expect(
      tester.widget<AnimatedSwitcher>(find.byType(AnimatedSwitcher)).duration,
      Duration.zero,
    );
  });

  testWidgets('haptics switch suppresses keypad vibration', (
    WidgetTester tester,
  ) async {
    SharedPreferences.setMockInitialValues({'hapticsEnabled': false});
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

    final sideField = _cardSideField();
    await tester.ensureVisible(sideField);
    await tester.pumpAndSettle();
    await tester.tap(sideField);
    await tester.pumpAndSettle();

    haptics.clear();
    await tester.tap(
      find.descendant(
        of: find.byType(NumberKeypad),
        matching: find.text('7'),
      ),
    );
    await tester.pump();

    expect(haptics, isEmpty);
  });

  testWidgets('rejected ring input shows reason and keeps value', (
    WidgetTester tester,
  ) async {
    SharedPreferences.setMockInitialValues({
      'baseSide': 600.0,
      'baseLength': 1000.0,
      'baseWeight': 1623.6,
      'baseShape': 'square',
      'seqSteps': jsonEncode([
        {
          's': 'ring',
          'v': [507.77, 846.28, 1000.0],
          'o': [0, 1, 2],
        },
      ]),
    });
    await tester.pumpWidget(const TiForgeApp());
    await tester.pumpAndSettle();

    final innerField = find.widgetWithText(DragNumberField, '内径');
    await tester.ensureVisible(innerField);
    await tester.pumpAndSettle();
    await tester.tap(innerField);
    await tester.pumpAndSettle();
    // 内径 900 ≥ 外径 846.28 → 无法配平
    await _typeOnKeypad(tester, '900');

    expect(find.text('内外径组合无法满足体积守恒'), findsOneWidget);
    expect(
      find.descendant(of: innerField, matching: find.text('508')),
      findsOneWidget,
    );

    // 等待提示条自动消失，避免遗留计时器
    await tester.pump(const Duration(milliseconds: 2000));
    await tester.pumpAndSettle();
  });

  testWidgets('finished cards show net weight and shape stat', (
    WidgetTester tester,
  ) async {
    SharedPreferences.setMockInitialValues({
      'baseSide': 600.0,
      'baseLength': 1000.0,
      'baseWeight': 1623.6,
      'baseShape': 'square',
      'seqSteps': jsonEncode([
        {'s': 'plate', 'v': [1000.0, 848.53, 424.26], 'o': [0, 1, 2]},
        {'s': 'ring', 'v': [507.77, 846.28, 1000.0], 'o': [0, 1, 2]},
        {'s': 'stepped', 'v': [677.03, 500.0, 677.03, 500.0], 'o': [0, 1, 2, 3]},
      ]),
    });
    await tester.pumpWidget(const TiForgeApp());
    await tester.pumpAndSettle();

    expect(find.text('净重 1624 kg'), findsNWidgets(3));
    expect(find.text('断面 849×424'), findsOneWidget);
    expect(find.text('壁厚 169 mm'), findsOneWidget);
    expect(find.text('总长 1000 mm'), findsOneWidget);
  });

  testWidgets('loss field updates card volume and summary', (
    WidgetTester tester,
  ) async {
    SharedPreferences.setMockInitialValues({
      'baseSide': 600.0,
      'baseLength': 1000.0,
      'baseWeight': 1623.6,
      'baseShape': 'square',
      'seqSteps': jsonEncode([
        {'s': 'square', 'v': [600.0, 1000.0], 'o': [0, 1]},
      ]),
    });
    await tester.pumpWidget(const TiForgeApp());
    await tester.pumpAndSettle();

    final lossField = find.widgetWithText(DragNumberField, '损耗量');
    await tester.ensureVisible(lossField);
    await tester.pumpAndSettle();
    await tester.tap(lossField);
    await tester.pumpAndSettle();
    // 损耗键盘始终带小数点
    expect(
      find.descendant(
        of: find.byType(NumberKeypad),
        matching: find.text('.'),
      ),
      findsOneWidget,
    );
    await _typeOnKeypad(tester, '5');

    expect(
      find.descendant(of: lossField, matching: find.text('5.0%')),
      findsOneWidget,
    );
    expect(find.textContaining('累计损耗 5.0%'), findsOneWidget);
    expect(
      find.descendant(
        of: find.widgetWithText(DragNumberField, '长度'),
        matching: find.text('950'),
      ),
      findsOneWidget,
    );

    // 支持 0.1% 的损耗小数
    await tester.tap(lossField);
    await tester.pumpAndSettle();
    await _tapKeypadDigits(tester, '2');
    await tester.tap(
      find.descendant(
        of: find.byType(NumberKeypad),
        matching: find.text('.'),
      ),
    );
    await tester.pump();
    await _tapKeypadDigits(tester, '5');
    await tester.tap(
      find.descendant(
        of: find.byType(NumberKeypad),
        matching: find.byIcon(Icons.check_rounded),
      ),
    );
    await tester.pumpAndSettle();

    expect(
      find.descendant(of: lossField, matching: find.text('2.5%')),
      findsOneWidget,
    );
    expect(
      find.descendant(
        of: find.widgetWithText(DragNumberField, '长度'),
        matching: find.text('975'),
      ),
      findsOneWidget,
    );
  });

  testWidgets('solver tab reverses billet from product', (
    WidgetTester tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    await tester.pumpWidget(const TiForgeApp());
    await tester.pumpAndSettle();

    await tester.tap(find.text('反算'));
    await tester.pumpAndSettle();

    expect(find.text('反算毛坯'), findsOneWidget);

    // 结果在列表底部，先滚动到可见
    await tester.dragUntilVisible(
      find.text('反算结果'),
      find.byType(ListView),
      const Offset(0, -200),
    );
    await tester.pumpAndSettle();
    expect(find.text('所需毛坯重量'), findsOneWidget);
    // 默认板坯 1000×600×300（V=1.8e8），密度 4.51 → 812 kg；方坯固定长度 1000
    expect(find.text('812 kg'), findsOneWidget);
    expect(find.textContaining('方坯 边长 424'), findsOneWidget);

    // 回到顶部切到环/管，显示三个环参数
    await tester.dragUntilVisible(
      find.text('环/管'),
      find.byType(ListView),
      const Offset(0, 200),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('环/管'));
    await tester.pumpAndSettle();
    expect(find.text('内径'), findsOneWidget);
    expect(find.text('外径'), findsOneWidget);
    expect(find.text('高'), findsOneWidget);
  });

  testWidgets('square cards show net weight only when last', (
    WidgetTester tester,
  ) async {
    SharedPreferences.setMockInitialValues({
      'baseSide': 600.0,
      'baseLength': 1000.0,
      'baseWeight': 1623.6,
      'baseShape': 'square',
      'seqSteps': jsonEncode([
        {'s': 'square', 'v': [600.0, 1000.0], 'o': [0, 1]},
        {'s': 'square', 'v': [600.0, 1000.0], 'o': [0, 1]},
      ]),
    });
    await tester.pumpWidget(const TiForgeApp());
    await tester.pumpAndSettle();

    expect(find.text('净重 1624 kg'), findsOneWidget);
  });

  testWidgets('solver derives the other billet dimension', (
    WidgetTester tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    await tester.pumpWidget(const TiForgeApp());
    await tester.pumpAndSettle();
    await tester.tap(find.text('反算'));
    await tester.pumpAndSettle();

    await tester.dragUntilVisible(
      find.text('边长'),
      find.byType(ListView),
      const Offset(0, -200),
    );
    await tester.pumpAndSettle();

    // 成品 1000×600×300（V=1.8e8）：先改边长 500 → 长度 720
    final sideField = find.widgetWithText(DragNumberField, '边长');
    await tester.tap(sideField);
    await tester.pumpAndSettle();
    await _typeOnKeypad(tester, '500');

    final lengthField = find.widgetWithText(DragNumberField, '长度');
    expect(
      find.descendant(of: lengthField, matching: find.text('720')),
      findsOneWidget,
    );

    // 再改长度为 800 → 边长 474
    await tester.tap(lengthField);
    await tester.pumpAndSettle();
    await _typeOnKeypad(tester, '800');
    expect(
      find.descendant(of: sideField, matching: find.text('474')),
      findsOneWidget,
    );
  });

  testWidgets('matrix cells share the same height', (
    WidgetTester tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    await tester.pumpWidget(const TiForgeApp());
    await tester.pumpAndSettle();

    final side = tester.getSize(_matrixSideField());
    final weight = tester.getSize(
      find.descendant(
        of: find.byType(MatrixPanel),
        matching: find.widgetWithText(DragNumberField, '重量'),
      ),
    );
    final length = tester.getSize(_matrixLengthField());
    final toggle = tester.getSize(
      find.byKey(const ValueKey('matrixShapeToggle')),
    );

    expect(weight.height, closeTo(side.height, 0.5));
    expect(length.height, closeTo(side.height, 0.5));
    expect(toggle.height, closeTo(side.height, 0.5));
  });

  testWidgets('solver loss tile is half of the content width', (
    WidgetTester tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    await tester.pumpWidget(const TiForgeApp());
    await tester.pumpAndSettle();
    await tester.tap(find.text('反算'));
    await tester.pumpAndSettle();

    await tester.dragUntilVisible(
      find.text('工艺损耗 (%)'),
      find.byType(ListView),
      const Offset(0, -200),
    );
    await tester.pumpAndSettle();

    final lossField = find.widgetWithText(DragNumberField, '损耗');
    final listWidth = tester.getSize(find.byType(ListView)).width;
    final expected = (listWidth - 2 * 16 - 6) / 2;
    expect(tester.getSize(lossField).width, closeTo(expected, .5));
  });

  testWidgets('theme color can be added and deleted', (
    WidgetTester tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    await tester.pumpWidget(const TiForgeApp());
    await tester.pumpAndSettle();
    await tester.tap(find.text('设置'));
    await tester.pumpAndSettle();

    // 长按颜色 → 上方气泡“删除”
    await tester.longPress(find.text('蓝色'));
    await tester.pumpAndSettle();
    expect(find.text('删除'), findsOneWidget);
    await tester.tap(find.text('删除'));
    await tester.pumpAndSettle();
    expect(find.text('蓝色'), findsNothing);

    final provider = tester
        .element(find.byType(ListView))
        .read<ForgingProvider>();
    expect(provider.themeColorName, '靛蓝');

    // 新增自定义颜色
    await tester.tap(find.text('添加'));
    await tester.pumpAndSettle();
    final fields = find.descendant(
      of: find.byType(AlertDialog),
      matching: find.byType(TextField),
    );
    await tester.enterText(fields.at(0), '我的蓝');
    await tester.enterText(fields.at(1), '#123456');
    await tester.tap(find.widgetWithText(FilledButton, '添加'));
    await tester.pumpAndSettle();

    expect(find.text('我的蓝'), findsOneWidget);
    expect(provider.themeColorName, '我的蓝');
    expect(provider.themeColorOption.seed.toARGB32(), 0xFF123456);
  });

  testWidgets('settings switches vibrate only when haptics enabled', (
    WidgetTester tester,
  ) async {
    SharedPreferences.setMockInitialValues({'hapticsEnabled': true});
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
    await tester.tap(find.text('设置'));
    await tester.pumpAndSettle();

    // 触觉开启：切换动画开关有震动
    await tester.tap(find.byType(Switch).first);
    await tester.pumpAndSettle();
    expect(haptics, isNotEmpty);

    // 关闭触觉（这一下切换仍会震动）
    await tester.tap(find.byType(Switch).last);
    await tester.pumpAndSettle();
    haptics.clear();

    // 触觉关闭后再切动画：不再震动
    await tester.tap(find.byType(Switch).first);
    await tester.pumpAndSettle();
    expect(haptics, isEmpty);
  });
  testWidgets('solver keeps inputs when switching tabs', (
    WidgetTester tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    await tester.pumpWidget(const TiForgeApp());
    await tester.pumpAndSettle();
    await tester.tap(find.text('反算'));
    await tester.pumpAndSettle();

    final lengthField = find.widgetWithText(DragNumberField, '长');
    await tester.ensureVisible(lengthField);
    await tester.pumpAndSettle();
    await tester.tap(lengthField);
    await tester.pumpAndSettle();
    await _typeOnKeypad(tester, '1200');
    expect(
      find.descendant(of: lengthField, matching: find.text('1200')),
      findsOneWidget,
    );

    await tester.tap(find.text('计算'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('反算'));
    await tester.pumpAndSettle();

    expect(
      find.descendant(of: lengthField, matching: find.text('1200')),
      findsOneWidget,
    );
  });

  testWidgets('solver supports plate billet', (WidgetTester tester) async {
    SharedPreferences.setMockInitialValues({});
    await tester.pumpWidget(const TiForgeApp());
    await tester.pumpAndSettle();
    await tester.tap(find.text('反算'));
    await tester.pumpAndSettle();

    final plateOption = find.descendant(
      of: find.byType(SegmentedToggle<BilletShape>),
      matching: find.text('板坯'),
    );
    await tester.ensureVisible(plateOption);
    await tester.pumpAndSettle();
    await tester.tap(plateOption);
    await tester.pumpAndSettle();

    final controller = tester
        .element(find.byType(SolverPage))
        .read<SolverController>();
    expect(controller.billetShape, BilletShape.plate);
    expect(controller.plateDims[2], closeTo(300, 1e-6));

    await tester.dragUntilVisible(
      find.textContaining('推荐毛坯 板坯'),
      find.byType(ListView),
      const Offset(0, -200),
    );
    await tester.pumpAndSettle();
    expect(find.textContaining('推荐毛坯 板坯'), findsOneWidget);
    expect(find.textContaining('× 高'), findsOneWidget);
  });
  testWidgets('header restores scheme name on cold start', (
    WidgetTester tester,
  ) async {
    final scheme = CalculationScheme(
      name: '方案 1',
      weight: 1623.6,
      sideOrDiameter: 600,
      length: 1000,
      shapeType: ShapeType.square,
      modOrder: const [ParamType.side, ParamType.length, ParamType.weight],
      steps: const [],
      gradeName: 'TA1',
      density: 4.51,
    );
    SharedPreferences.setMockInitialValues({
      'baseSide': 600.0,
      'baseLength': 1000.0,
      'baseWeight': 1623.6,
      'baseShape': 'square',
      'schemes': jsonEncode([scheme.toJson()]),
      'currentSchemeName': '方案 1',
    });
    await tester.pumpWidget(const TiForgeApp());
    await tester.pumpAndSettle();

    expect(find.text('方案 1'), findsOneWidget);
    expect(find.text('未命名方案'), findsNothing);
  });
  testWidgets('keypad decimal input keeps one decimal place', (
    WidgetTester tester,
  ) async {
    SharedPreferences.setMockInitialValues({
      'displayPrecision': 0.1,
      'baseSide': 600.0,
      'baseLength': 1000.0,
      'baseWeight': 1623.6,
      'baseShape': 'square',
    });
    await tester.pumpWidget(const TiForgeApp());
    await tester.pumpAndSettle();

    final sideField = _matrixSideField();
    await tester.tap(sideField);
    await tester.pumpAndSettle();
    // 精度 0.1：5 行键盘，含小数点，对号整行
    expect(
      find.descendant(
        of: find.byType(NumberKeypad),
        matching: find.text('.'),
      ),
      findsOneWidget,
    );
    await _tapKeypadDigits(tester, '605');
    await tester.tap(
      find.descendant(
        of: find.byType(NumberKeypad),
        matching: find.text('.'),
      ),
    );
    await tester.pump();
    await _tapKeypadDigits(tester, '5');
    await tester.tap(
      find.descendant(
        of: find.byType(NumberKeypad),
        matching: find.byIcon(Icons.check_rounded),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('605.5'), findsWidgets);
    expect(find.text('方坯 605.5 × 1000.0 mm'), findsOneWidget);

    // 第二个小数点被忽略：输入 70..5 得到 70.5
    await tester.tap(sideField);
    await tester.pumpAndSettle();
    await _tapKeypadDigits(tester, '70');
    for (var i = 0; i < 2; i++) {
      await tester.tap(
        find.descendant(
          of: find.byType(NumberKeypad),
          matching: find.text('.'),
        ),
      );
      await tester.pump();
    }
    await _tapKeypadDigits(tester, '5');
    await tester.tap(
      find.descendant(
        of: find.byType(NumberKeypad),
        matching: find.byIcon(Icons.check_rounded),
      ),
    );
    await tester.pumpAndSettle();

    expect(
      find.descendant(of: sideField, matching: find.text('70.5')),
      findsOneWidget,
    );
  });

  testWidgets('narrow screens keep rows aligned without overflow', (
    WidgetTester tester,
  ) async {
    tester.view.physicalSize = const Size(360, 780);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    SharedPreferences.setMockInitialValues({
      'baseSide': 600.0,
      'baseLength': 1000.0,
      'baseWeight': 1623.6,
      'baseShape': 'square',
      'seqSteps': jsonEncode([
        {'s': 'square', 'v': [600.0, 1000.0], 'o': [0, 1]},
        {'s': 'plate', 'v': [950.0, 848.53, 424.26], 'o': [0, 1, 2]},
        {'s': 'ring', 'v': [507.77, 846.28, 950.0], 'o': [0, 1, 2]},
        {
          's': 'stepped',
          'v': [677.03, 475.0, 677.03, 475.0],
          'o': [0, 1, 2, 3],
        },
      ]),
    });
    await tester.pumpWidget(const TiForgeApp());
    await tester.pumpAndSettle();

    // 四参数卡片在窄屏上不溢出，且四个尺寸格同高
    for (final label in ['直径1', '长度1', '直径2', '长度2']) {
      final field = find.descendant(
        of: find.byType(SequencePanel),
        matching: find.widgetWithText(DragNumberField, label),
      );
      expect(tester.getSize(field).height, closeTo(56, .5), reason: label);
    }
    expect(tester.takeException(), isNull);
  });
}
