import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/billet_solver.dart';
import '../models/forging_provider.dart';
import '../models/solver_controller.dart';
import '../theme/app_constants.dart';
import '../theme/design_tokens.dart';
import '../widgets/drag_number_field.dart';
import '../widgets/settings_widgets.dart';
import '../widgets/shape_picker.dart';

/// 反算页：由成品尺寸反推所需毛坯重量与尺寸。
///
/// 状态由 [SolverController] 持有，因此切换页签不会丢失；与计算页的
/// 毛坯/序列无关，只做一次性换算，不写回任何状态。
class SolverPage extends StatelessWidget {
  const SolverPage({super.key});

  @override
  Widget build(BuildContext context) {
    final p = context.watch<ForgingProvider>();
    final c = context.watch<SolverController>();

    final square = c.squareSolution(p.density);
    final plate = c.plateSolution(p.density);
    final recommendation = plate != null
        ? '板坯 长 ${formatDimension(plate.length, p.displayPrecision)}'
              ' × 宽 ${formatDimension(plate.width, p.displayPrecision)}'
              ' × 高 ${formatDimension(plate.height, p.displayPrecision)} mm'
        : square != null
        ? '${square.isSquare ? '方坯' : '圆坯'} '
              '${square.isSquare ? '边长' : '直径'} '
              '${formatDimension(square.sideOrDiameter, p.displayPrecision)}'
              ' × 长度 ${formatDimension(square.length, p.displayPrecision)} mm'
        : null;

    return Scaffold(
      appBar: AppBar(title: const Text('反算毛坯')),
      body: SafeArea(
        bottom: false,
        child: ListView(
          padding: EdgeInsets.fromLTRB(
            kPagePadding,
            kSpace4,
            kPagePadding,
            MediaQuery.viewPaddingOf(context).bottom + kFloatingNavClearance,
          ),
          children: [
            Text(
              '独立换算：由成品尺寸反推所需毛坯，不会修改计算页的参数与序列。',
              style: AppTextStyles.caption.copyWith(
                color: AppPalette.inkTertiary,
              ),
            ),
            const SizedBox(height: 20),

            _sectionHeader('成品形状'),
            _shapeSelector(context, c),
            const SizedBox(height: 20),

            _sectionHeader('成品尺寸 (mm)'),
            _dimensionRow(p, c),
            const SizedBox(height: 20),

            _sectionHeader('工艺损耗 (%)'),
            Align(
              alignment: Alignment.centerLeft,
              child: SizedBox(
                width: (MediaQuery.sizeOf(context).width -
                        2 * kPagePadding -
                        6) /
                    2,
                child: DragNumberField(
                  label: '损耗',
                  value: c.lossPercent,
                  min: 0,
                  max: 50,
                  unit: '%',
                  step: 1,
                  decimals: 1,
                  onChanged: (v) {
                    c.setLoss(v);
                    return true;
                  },
                ),
              ),
            ),
            const SizedBox(height: 20),

            _sectionHeader('毛坯条件'),
            SegmentedToggle<BilletShape>(
              value: c.billetShape,
              options: const [
                BilletShape.square,
                BilletShape.round,
                BilletShape.plate,
              ],
              labelFormatter: (s) => switch (s) {
                BilletShape.square => '方坯',
                BilletShape.round => '圆坯',
                BilletShape.plate => '板坯',
              },
              height: kTileHeight,
              onChanged: c.setBilletShape,
            ),
            const SizedBox(height: 10),
            if (c.billetShape == BilletShape.plate)
              Row(
                children: [
                  for (var i = 0; i < 3; i++) ...[
                    if (i > 0) const SizedBox(width: 6),
                    Expanded(
                      child: DragNumberField(
                        label: const ['长', '宽', '高'][i],
                        value: c.plateDims[i],
                        min: kMinInputValue,
                        max: kMaxInputValue,
                        unit: 'mm',
                        step: p.sliderStep.toDouble(),
                        decimals: p.displayDecimals,
                        active: c.plateDimActive(i),
                        onChanged: (v) {
                          c.setPlateDim(i, v);
                          return true;
                        },
                      ),
                    ),
                  ],
                ],
              )
            else
              Row(
                children: [
                  Expanded(
                    child: DragNumberField(
                      label: c.billetShape == BilletShape.square
                          ? '边长'
                          : '直径',
                      value: square?.sideOrDiameter ?? c.billetSide,
                      min: kMinInputValue,
                      max: kMaxInputValue,
                      unit: 'mm',
                      step: p.sliderStep.toDouble(),
                      decimals: p.displayDecimals,
                      onChanged: (v) {
                        c.setBilletSide(v);
                        return true;
                      },
                    ),
                  ),
                  const SizedBox(width: kRowGap),
                  Expanded(
                    child: DragNumberField(
                      label: '长度',
                      value: square?.length ?? c.billetLength,
                      min: kMinInputValue,
                      max: kMaxInputValue,
                      unit: 'mm',
                      step: p.sliderStep.toDouble(),
                      decimals: p.displayDecimals,
                      onChanged: (v) {
                        c.setBilletLength(v);
                        return true;
                      },
                    ),
                  ),
                ],
              ),
            const SizedBox(height: 20),

            _sectionHeader('反算结果'),
            _result(
              p,
              recommendation: recommendation,
              weightKg: plate?.weightKg ?? square?.weightKg,
              targetVolume: plate?.targetVolume ?? square?.targetVolume,
              billetVolume: plate?.billetVolume ?? square?.billetVolume,
              lossPercent: c.lossPercent,
            ),
          ],
        ),
      ),
    );
  }

  Widget _sectionHeader(String title) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Text(
        title,
        style: AppTextStyles.sectionTitle.copyWith(
          color: AppPalette.inkTertiary,
        ),
      ),
    );
  }

  Widget _shapeSelector(BuildContext context, SolverController c) {
    return Row(
      children: [
        for (var i = 0; i < kStepShapeOptions.length; i++) ...[
          if (i > 0) const SizedBox(width: kSpace6),
          Expanded(child: _shapeTile(context, c, kStepShapeOptions[i])),
        ],
      ],
    );
  }

  Widget _shapeTile(BuildContext context, SolverController c, StepShape shape) {
    final cs = Theme.of(context).colorScheme;
    final selected = shape == c.shape;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () => c.selectShape(shape),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 150),
        height: kTileHeight,
        decoration: BoxDecoration(
          color: selected ? appTint(cs.primary) : AppPalette.fill,
          borderRadius: BorderRadius.circular(kRadiusControl),
          border: Border.all(
            color: selected ? cs.primary : AppPalette.hairline,
            width: selected ? 1.2 : 1,
          ),
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            StepShapeIcon(
              shape,
              size: 22,
              color: selected ? cs.primary : AppPalette.inkTertiary,
            ),
            const SizedBox(height: 2),
            Text(
              shape.label,
              style: AppTextStyles.label.copyWith(
                fontWeight: selected ? FontWeight.w600 : FontWeight.w400,
                color: selected ? cs.primary : AppPalette.inkSecondary,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _dimensionRow(ForgingProvider p, SolverController c) {
    final labels = c.shape.fieldLabels;
    final compact = labels.length > 3;
    return Row(
      children: [
        for (var i = 0; i < labels.length; i++) ...[
          if (i > 0) const SizedBox(width: kSpace6),
          Expanded(
            child: DragNumberField(
              label: labels[i],
              value: i < c.values.length ? c.values[i] : 0,
              min: c.shape == StepShape.ring && i == 0
                  ? 0
                  : kMinInputValue,
              max: kMaxInputValue,
              unit: 'mm',
              step: p.sliderStep.toDouble(),
              compact: compact,
              decimals: p.displayDecimals,
              onChanged: (v) {
                c.setValue(i, v);
                return true;
              },
            ),
          ),
        ],
      ],
    );
  }

  Widget _result(
    ForgingProvider p, {
    required String? recommendation,
    required double? weightKg,
    required double? targetVolume,
    required double? billetVolume,
    required double lossPercent,
  }) {
    if (recommendation == null ||
        weightKg == null ||
        targetVolume == null ||
        billetVolume == null) {
      return Container(
        padding: const EdgeInsets.all(kCardPadding),
        decoration: appCardDecoration(),
        child: Text(
          '请填写有效的成品尺寸与毛坯条件',
          style: AppTextStyles.body.copyWith(
            color: AppPalette.inkSecondary,
          ),
        ),
      );
    }
    final weightText = p.formatDisplayWeight(weightKg);
    final weightParts = weightText.split(' ');
    return Container(
      padding: const EdgeInsets.all(kCardPadding),
      decoration: appCardDecoration(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            '所需毛坯重量',
            style: AppTextStyles.label.copyWith(
              color: AppPalette.inkTertiary,
            ),
          ),
          const SizedBox(height: 2),
          Text.rich(
            TextSpan(
              children: [
                TextSpan(
                  text: weightParts.first,
                  style: AppTextStyles.value(
                    size: 26,
                    weight: FontWeight.w700,
                  ),
                ),
                TextSpan(
                  text: ' ${weightParts.skip(1).join(' ')}',
                  style: AppTextStyles.caption.copyWith(
                    fontWeight: FontWeight.w600,
                    color: AppPalette.inkTertiary,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 10),
          const Divider(height: 1),
          const SizedBox(height: 10),
          Text(
            '推荐毛坯 $recommendation',
            style: AppTextStyles.body.copyWith(
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            '毛坯体积 ${formatWeightText(billetVolume)} mm³ · '
            '成品净重 ${p.formatDisplayWeight(targetVolume * p.density * 1e-6)}',
            style: AppTextStyles.caption.copyWith(
              color: AppPalette.inkTertiary,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            '按当前牌号 ${p.alloyGradeName}（${p.density.toStringAsFixed(2)} g/cm³）'
            '与损耗 ${lossPercent.toStringAsFixed(1)}% 计算',
            style: AppTextStyles.caption.copyWith(
              color: AppPalette.inkTertiary,
            ),
          ),
        ],
      ),
    );
  }
}
