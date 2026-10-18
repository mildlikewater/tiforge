import 'package:flutter/material.dart';
import '../theme/app_experience.dart';
import 'package:provider/provider.dart';
import '../models/forging_provider.dart';
import '../theme/app_constants.dart';
import 'drag_number_field.dart';

/// 毛坯参数 2×2 面板：单击数字弹出自带小键盘输入，不支持长按拖动。
class MatrixPanel extends StatelessWidget {
  const MatrixPanel({super.key});

  @override
  Widget build(BuildContext context) {
    final p = context.watch<ForgingProvider>();
    final cs = Theme.of(context).colorScheme;

    return Container(
      decoration: surfaceBoxDecoration(
        cs,
        radius: kRadius24,
        colorAlpha: 64,
        borderAlpha: 128,
        borderWidth: 1.5,
      ),
      padding: const EdgeInsets.all(kSpace12),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          // 两行都等高：形状开关、边长、重量、长度四个格子高度一致
          IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Expanded(child: _buildShapeToggle(context, p, cs)),
                const SizedBox(width: kSpace10),
                Expanded(
                  child: _buildParamCell(
                    label: p.isSquare ? '边长 mm' : '直径 mm',
                    decimals: p.displayDecimals,
                    value: p.sideOrDiameter,
                    active: p.isParamActive(ParamType.side),
                    onChanged: (v) {
                      p.setSideOrDiameter(v);
                      return true;
                    },
                    cs: cs,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: kSpace10),
          IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Expanded(
                  child: _buildParamCell(
                    label: '重量',
                    value: p.displayWeightForUnit(),
                    active: p.isParamActive(ParamType.weight),
                    suffix: _weightUnitChip(context, p, cs),
                    formatValue: formatWeightText,
                    onChanged: (v) {
                      p.setWeight(p.weightInputToKg(v));
                      return true;
                    },
                    cs: cs,
                  ),
                ),
                const SizedBox(width: kSpace10),
                Expanded(
                  child: _buildParamCell(
                    label: '长度 mm',
                    decimals: p.displayDecimals,
                    value: p.length,
                    active: p.isParamActive(ParamType.length),
                    onChanged: (v) {
                      p.setLength(v);
                      return true;
                    },
                    cs: cs,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildParamCell({
    required String label,
    required double value,
    required bool active,
    required bool Function(double) onChanged,
    required ColorScheme cs,
    Widget? suffix,
    String Function(double)? formatValue,
    int decimals = 0,
  }) {
    return Stack(
      clipBehavior: Clip.none,
      fit: StackFit.expand,
      children: [
        DragNumberField(
          label: label,
          labelSuffix: suffix,
          value: value,
          min: kMinInputValue,
          max: kMaxInputValue,
          unit: '',
          step: 1,
          enableDrag: false,
          formatValue: formatValue,
          decimals: decimals,
          onChanged: onChanged,
        ),
        if (active)
          Positioned(
            right: 0,
            top: 0,
            child: Container(
              width: 7,
              height: 7,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: cs.primary,
              ),
            ),
          ),
      ],
    );
  }

  Widget _weightUnitChip(BuildContext context, ForgingProvider p, ColorScheme cs) {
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
          color: cs.primaryContainer.withAlpha(160),
          borderRadius: BorderRadius.circular(4),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              p.weightUnitLabel,
              style: TextStyle(
                fontSize: 10,
                fontWeight: FontWeight.w600,
                color: cs.onPrimaryContainer,
              ),
            ),
            const SizedBox(width: 2),
            Icon(Icons.swap_vert, size: 9, color: cs.onPrimaryContainer),
          ],
        ),
      ),
    );
  }

  Widget _buildShapeToggle(BuildContext context, ForgingProvider p, ColorScheme cs) {
    final isSq = p.isSquare;

    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () {
        AppExperience.of(context).light();
        FocusManager.instance.primaryFocus?.unfocus();
        p.setShapeType(isSq ? ShapeType.round : ShapeType.square);
      },
      child: Container(
        key: const ValueKey('matrixShapeToggle'),
        height: 52,
        decoration: BoxDecoration(
          color: cs.surfaceContainerHighest,
          borderRadius: BorderRadius.circular(kRadius12),
        ),
        // 不使用 LayoutBuilder（它不支持 IntrinsicHeight 的固有尺寸查询）。
        child: Stack(
          alignment: Alignment.center,
          children: [
            AnimatedAlign(
              duration: AppExperience.of(context).motion(
                context,
                const Duration(milliseconds: 400),
              ),
              curve: Curves.elasticOut,
              alignment: isSq
                  ? Alignment.centerLeft
                  : Alignment.centerRight,
              child: FractionallySizedBox(
                widthFactor: 0.5,
                heightFactor: 1,
                child: Container(
                  decoration: BoxDecoration(
                    color: cs.primary,
                    borderRadius: BorderRadius.circular(kRadius12),
                  ),
                ),
              ),
            ),
            Row(
              children: [
                Expanded(
                  child: Center(
                    child: Icon(
                      Icons.square_outlined,
                      size: 26,
                      color: isSq ? cs.onPrimary : cs.onSurfaceVariant,
                    ),
                  ),
                ),
                Expanded(
                  child: Center(
                    child: Icon(
                      Icons.circle_outlined,
                      size: 26,
                      color: !isSq ? cs.onPrimary : cs.onSurfaceVariant,
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
