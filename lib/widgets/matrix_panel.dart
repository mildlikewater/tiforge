import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/forging_provider.dart';
import '../theme/app_experience.dart';
import '../theme/app_constants.dart';
import '../theme/design_tokens.dart';
import 'drag_number_field.dart';

/// 毛坯参数 2×2 面板：单击数字弹出自带小键盘输入，不支持长按拖动。
class MatrixPanel extends StatelessWidget {
  const MatrixPanel({super.key});

  @override
  Widget build(BuildContext context) {
    final p = context.watch<ForgingProvider>();
    final cs = Theme.of(context).colorScheme;

    return Container(
      decoration: appCardDecoration(),
      padding: const EdgeInsets.all(kCardPadding),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          // 两行都等高：形状开关、边长、重量、长度四个格子高度一致
          SizedBox(
            height: kTileHeight,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Expanded(child: _buildShapeToggle(context, p, cs)),
                const SizedBox(width: kRowGap),
                Expanded(
                  child: DragNumberField(
                    label: p.isSquare ? '边长' : '直径',
                    value: p.sideOrDiameter,
                    min: kMinInputValue,
                    max: kMaxInputValue,
                    unit: 'mm',
                    step: 1,
                    decimals: p.displayDecimals,
                    enableDrag: false,
                    active: p.isParamLatest(ParamType.side),
                    onChanged: (v) {
                      p.setSideOrDiameter(v);
                      return true;
                    },
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: kRowGap),
          SizedBox(
            height: kTileHeight,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Expanded(
                  child: DragNumberField(
                    label: '重量',
                    labelSuffix: _weightUnitChip(context, p, cs),
                    value: p.displayWeightForUnit(),
                    min: kMinInputValue,
                    max: kMaxInputValue,
                    unit: '',
                    step: 1,
                    enableDrag: false,
                    formatValue: formatWeightText,
                    active: p.isParamLatest(ParamType.weight),
                    onChanged: (v) {
                      p.setWeight(p.weightInputToKg(v));
                      return true;
                    },
                  ),
                ),
                const SizedBox(width: kRowGap),
                Expanded(
                  child: DragNumberField(
                    label: '长度',
                    value: p.length,
                    min: kMinInputValue,
                    max: kMaxInputValue,
                    unit: 'mm',
                    step: 1,
                    decimals: p.displayDecimals,
                    enableDrag: false,
                    active: p.isParamLatest(ParamType.length),
                    onChanged: (v) {
                      p.setLength(v);
                      return true;
                    },
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _weightUnitChip(
    BuildContext context,
    ForgingProvider p,
    ColorScheme cs,
  ) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      // 吞掉单击，避免点到单位时误开输入键盘
      onTap: () {},
      onLongPress: () {
        AppExperience.of(context).medium();
        FocusManager.instance.primaryFocus?.unfocus();
        p.toggleWeightUnit();
      },
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 4),
        decoration: BoxDecoration(
          color: appTint(cs.primary, .08),
          borderRadius: BorderRadius.circular(kRadiusChip),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              p.weightUnitLabel,
              style: AppTextStyles.label.copyWith(
                fontWeight: FontWeight.w600,
                color: cs.primary,
              ),
            ),
            const SizedBox(width: 2),
            Icon(Icons.swap_vert, size: 9, color: cs.primary),
          ],
        ),
      ),
    );
  }

  /// 方/圆切换：两个 56 高的形状格，选中项淡主色底 + 主色细边。
  Widget _buildShapeToggle(
    BuildContext context,
    ForgingProvider p,
    ColorScheme cs,
  ) {
    final isSq = p.isSquare;

    return Row(
      key: const ValueKey('matrixShapeToggle'),
      children: [
        Expanded(
          child: _shapeCell(
            context,
            cs,
            selected: isSq,
            icon: Icons.square_outlined,
            onTap: () {
              if (!isSq) _switchShape(context, p, ShapeType.square);
            },
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: _shapeCell(
            context,
            cs,
            selected: !isSq,
            icon: Icons.circle_outlined,
            onTap: () {
              if (isSq) _switchShape(context, p, ShapeType.round);
            },
          ),
        ),
      ],
    );
  }

  void _switchShape(BuildContext context, ForgingProvider p, ShapeType type) {
    AppExperience.of(context).light();
    FocusManager.instance.primaryFocus?.unfocus();
    p.setShapeType(type);
  }

  Widget _shapeCell(
    BuildContext context,
    ColorScheme cs, {
    required bool selected,
    required IconData icon,
    required VoidCallback onTap,
  }) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: AnimatedContainer(
        duration: AppExperience.of(context).motion(
          context,
          const Duration(milliseconds: 150),
        ),
        decoration: BoxDecoration(
          color: selected ? appTint(cs.primary) : AppPalette.fill,
          borderRadius: BorderRadius.circular(kRadiusControl),
          border: Border.all(
            color: selected ? cs.primary : AppPalette.hairline,
            width: selected ? 1.2 : 1,
          ),
        ),
        child: Center(
          child: Icon(
            icon,
            size: 24,
            color: selected ? cs.primary : AppPalette.inkTertiary,
          ),
        ),
      ),
    );
  }
}
