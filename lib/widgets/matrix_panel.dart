import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import '../models/forging_provider.dart';
import 'drag_number_field.dart';

/// 毛坯输入允许的最小/最大值（仅用于保证数值为正）。
const double _kMinValue = 0.01;
const double _kMaxValue = 1e8;

/// 毛坯参数 2×2 面板：单击数字弹出自带小键盘输入，不支持长按拖动。
class MatrixPanel extends StatelessWidget {
  const MatrixPanel({super.key});

  @override
  Widget build(BuildContext context) {
    final p = context.watch<ForgingProvider>();
    final cs = Theme.of(context).colorScheme;

    return Container(
      decoration: BoxDecoration(
        color: cs.surfaceContainerHighest.withAlpha(64),
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: cs.outlineVariant.withAlpha(128), width: 1.5),
      ),
      padding: const EdgeInsets.all(12),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              Expanded(child: _buildShapeToggle(p, cs)),
              const SizedBox(width: 10),
              Expanded(
                child: _buildParamCell(
                  label: p.isSquare ? '边长 mm' : '直径 mm',
                  value: p.displaySideOrDiameter(),
                  active: p.isParamActive(ParamType.side),
                  onChanged: (v) => p.setSideOrDiameter(v),
                  cs: cs,
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: _buildParamCell(
                  label: '重量',
                  value: p.displayWeightForUnit(),
                  active: p.isParamActive(ParamType.weight),
                  suffix: _weightUnitChip(p, cs),
                  formatValue: formatWeightText,
                  onChanged: (v) => p.setWeight(p.weightInputToKg(v)),
                  cs: cs,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _buildParamCell(
                  label: '长度 mm',
                  value: p.displayLength(),
                  active: p.isParamActive(ParamType.length),
                  onChanged: (v) => p.setLength(v),
                  cs: cs,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildParamCell({
    required String label,
    required double value,
    required bool active,
    required ValueChanged<double> onChanged,
    required ColorScheme cs,
    Widget? suffix,
    String Function(double)? formatValue,
  }) {
    return Stack(
      clipBehavior: Clip.none,
      children: [
        DragNumberField(
          label: label,
          labelSuffix: suffix,
          value: value,
          min: _kMinValue,
          max: _kMaxValue,
          unit: '',
          step: 1,
          enableDrag: false,
          formatValue: formatValue,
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

  Widget _weightUnitChip(ForgingProvider p, ColorScheme cs) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      // 吞掉单击，避免点到单位时误开输入键盘
      onTap: () {},
      onLongPress: () {
        HapticFeedback.mediumImpact();
        FocusManager.instance.primaryFocus?.unfocus();
        p.toggleWeightUnit();
      },
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 1),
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
                fontSize: 11,
                fontWeight: FontWeight.w600,
                color: cs.onPrimaryContainer,
              ),
            ),
            const SizedBox(width: 2),
            Icon(Icons.swap_vert, size: 10, color: cs.onPrimaryContainer),
          ],
        ),
      ),
    );
  }

  Widget _buildShapeToggle(ForgingProvider p, ColorScheme cs) {
    final isSq = p.isSquare;

    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () {
        HapticFeedback.lightImpact();
        FocusManager.instance.primaryFocus?.unfocus();
        p.setShapeType(isSq ? ShapeType.round : ShapeType.square);
      },
      child: Container(
        height: 52,
        decoration: BoxDecoration(
          color: cs.surfaceContainerHighest,
          borderRadius: BorderRadius.circular(12),
        ),
        child: LayoutBuilder(
          builder: (context, constraints) {
            final halfW = constraints.maxWidth / 2;

            return Stack(
              alignment: Alignment.center,
              children: [
                AnimatedAlign(
                  duration: const Duration(milliseconds: 400),
                  curve: Curves.elasticOut,
                  alignment: isSq
                      ? Alignment.centerLeft
                      : Alignment.centerRight,
                  child: Container(
                    width: halfW,
                    height: 52,
                    decoration: BoxDecoration(
                      color: cs.primary,
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                ),
                Row(
                  children: [
                    SizedBox(
                      width: halfW,
                      child: Center(
                        child: Icon(
                          Icons.square_outlined,
                          size: 26,
                          color: isSq ? cs.onPrimary : cs.onSurfaceVariant,
                        ),
                      ),
                    ),
                    SizedBox(
                      width: halfW,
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
            );
          },
        ),
      ),
    );
  }
}
