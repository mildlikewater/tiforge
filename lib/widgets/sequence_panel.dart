import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/forging_provider.dart';
import '../models/sequence.dart';
import '../theme/app_constants.dart';
import '../theme/design_tokens.dart';
import 'drag_number_field.dart';
import 'shape_picker.dart';

/// 镦拔序列计算面板：自由增删的串联计算卡片。
class SequencePanel extends StatelessWidget {
  const SequencePanel({super.key});

  @override
  Widget build(BuildContext context) {
    final p = context.watch<ForgingProvider>();
    final steps = p.sequenceSteps;

    if (!p.hasBaseValues) {
      return const Center(
        child: Text(
          '请输入毛坯参数后开始计算',
          style: TextStyle(
            fontSize: 13,
            color: AppPalette.inkTertiary,
          ),
        ),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _BaseSummary(p),
        const SizedBox(height: kCardGap),
        for (var i = 0; i < steps.length; i++) ...[
          _StepCard(index: i, step: steps[i]),
          const SizedBox(height: kCardGap),
        ],
        if (steps.isEmpty)
          const Padding(
            padding: EdgeInsets.symmetric(vertical: kSpace10),
            child: Center(
              child: Text(
                '点击下方加号新增一步',
                style: TextStyle(
                  fontSize: 12,
                  color: AppPalette.inkTertiary,
                ),
              ),
            ),
          ),
        _Actions(p: p),
      ],
    );
  }
}

class _Actions extends StatelessWidget {
  final ForgingProvider p;

  const _Actions({required this.p});

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;

    return Row(
      children: [
        Container(
          height: 42,
          decoration: BoxDecoration(
            color: AppPalette.surface,
            borderRadius: BorderRadius.circular(kRadiusControl),
            border: Border.all(color: AppPalette.hairline),
          ),
          child: Row(
            children: [
              _IconAction(
                icon: Icons.undo,
                enabled: p.canUndo,
                onTap: p.undo,
              ),
              Container(width: 1, height: 42, color: AppPalette.hairline),
              _IconAction(
                icon: Icons.redo,
                enabled: p.canRedo,
                onTap: p.redo,
              ),
            ],
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: SizedBox(
            height: 42,
            child: FilledButton.icon(
              onPressed: p.addSequenceStep,
              icon: const Icon(Icons.add, size: 18),
              label: const Text('新增一步'),
              style: FilledButton.styleFrom(
                backgroundColor: appTint(cs.primary),
                foregroundColor: cs.primary,
                side: BorderSide(color: cs.primary),
                elevation: 0,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(kRadiusControl),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _IconAction extends StatelessWidget {
  final IconData icon;
  final bool enabled;
  final VoidCallback onTap;

  const _IconAction({
    required this.icon,
    required this.enabled,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 42,
      height: 42,
      child: IconButton(
        padding: EdgeInsets.zero,
        onPressed: enabled ? onTap : null,
        icon: Icon(
          icon,
          size: 20,
          color: enabled ? AppPalette.inkSecondary : AppPalette.inkTertiary,
        ),
      ),
    );
  }
}

class _BaseSummary extends StatelessWidget {
  final ForgingProvider p;

  const _BaseSummary(this.p);

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;

    return Container(
      padding: const EdgeInsets.all(kCardPadding),
      decoration: appCardDecoration(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Icon(
                p.isSquare ? Icons.square_outlined : Icons.circle_outlined,
                size: 18,
                color: cs.primary,
              ),
              const SizedBox(width: 8),
              Text(
                '毛坯',
                style: AppTextStyles.label.copyWith(
                  color: AppPalette.inkTertiary,
                ),
              ),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  '${p.isSquare ? '方坯' : '圆坯'} ${formatDimension(p.sideOrDiameter, p.displayPrecision)} × ${formatDimension(p.length, p.displayPrecision)} mm',
                  style: AppTextStyles.numeric(size: 13),
                ),
              ),
              Text(
                p.formatDisplayWeight(p.weight),
                style: AppTextStyles.numeric(size: 13),
              ),
            ],
          ),
          if (p.cumulativeLoss > 1e-6) ...[
            const SizedBox(height: 4),
            Text(
              '累计损耗 ${(p.cumulativeLoss * 100).toStringAsFixed(1)}% · 净重 ${p.formatDisplayWeight(p.netWeightKg)}',
              style: AppTextStyles.caption.copyWith(
                color: AppPalette.inkTertiary,
                fontFeatures: AppTextStyles.tabular,
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _StepCard extends StatelessWidget {
  final int index;
  final SequenceStep step;

  const _StepCard({required this.index, required this.step});

  @override
  Widget build(BuildContext context) {
    final p = context.watch<ForgingProvider>();
    final cs = Theme.of(context).colorScheme;
    final shape = p.sequenceStepShape(index);
    final squareRound = shape.isSquareRound;
    final label = p.sequenceStepLabel(index);
    final deformation = p.sequenceStepDeformation(index);
    final aspectRatio = p.sequenceStepAspectRatio(index);
    final stepStep = p.sliderStep.toDouble();
    final stats = p.sequenceStepStats(index);

    return Dismissible(
      key: ValueKey(step.id),
      direction: DismissDirection.horizontal,
      onDismissed: (_) => p.removeSequenceStep(index),
      background: _deleteBackground(cs, Alignment.centerLeft),
      secondaryBackground: _deleteBackground(cs, Alignment.centerRight),
      child: Container(
        padding: const EdgeInsets.all(kCardPadding),
        decoration: appCardDecoration(),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // 整行等高：字段、形状按钮、镦/拔与右侧信息列在同一高度内对齐
            SizedBox(
              height: kTileHeight,
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // 最左侧：形状按钮（点击弹出 5 种形状选择框）
                  StepShapeButton(
                    shape: shape,
                    onSelected: (s) => p.setSequenceStepShape(index, s),
                  ),
                  const SizedBox(width: 8),
                  if (squareRound) ...[
                    // 方坯/圆坯：镦/拔 + 边长(直径) + 长度 + 变形/高径比/损耗
                    Center(
                      child: SizedBox(
                        width: 22,
                        child: Text(
                          label,
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w600,
                            color: label == '-'
                                ? AppPalette.inkTertiary
                                : AppPalette.inkSecondary,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 6),
                    Expanded(child: _field(context, p, cs, 0, stepStep)),
                    const SizedBox(width: 6),
                    Expanded(child: _field(context, p, cs, 1, stepStep)),
                    const SizedBox(width: 6),
                    // 三行信息：标签左对齐、数值右对齐，统一 10.5 / w600
                    Center(
                      child: SizedBox(
                        width: 64,
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            _infoRow(
                              '变形量',
                              deformation == null
                                  ? '-'
                                  : '${(deformation.abs() * 100).toStringAsFixed(0)}%',
                            ),
                            const SizedBox(height: 2),
                            _infoRow(
                              '高径比',
                              aspectRatio == null
                                  ? '-'
                                  : aspectRatio.toStringAsFixed(2),
                            ),
                            const SizedBox(height: 2),
                            _lossField(p, oneLine: true),
                          ],
                        ),
                      ),
                    ),
                  ] else ...[
                    // 成品形状：3 或 4 个尺寸参数 + 右侧损耗
                    for (var f = 0; f < shape.fieldCount; f++) ...[
                      if (f > 0) const SizedBox(width: 6),
                      Expanded(
                        child: _field(
                          context,
                          p,
                          cs,
                          f,
                          stepStep,
                          compact: true,
                        ),
                      ),
                    ],
                    const SizedBox(width: 6),
                    Center(
                      child: SizedBox(
                        width: 36,
                        child: _lossField(p),
                      ),
                    ),
                  ],
                ],
              ),
            ),
            if (stats.isNotEmpty) ...[
              const SizedBox(height: 8),
              _statsRow(stats),
            ],
          ],
        ),
      ),
    );
  }

  /// 卡片右侧的损耗输入：有变形信息时一行“损耗：xx%”，单独放置时两行。
  Widget _lossField(ForgingProvider p, {bool oneLine = false}) {
    return DragNumberField(
      label: oneLine ? '损耗量' : '损耗',
      value: p.sequenceStepLossPercent(index),
      min: 0,
      max: 50,
      unit: '',
      step: 1,
      decimals: 1,
      bare: true,
      dense: oneLine,
      enableDrag: false,
      formatValue: (v) => '${v.toStringAsFixed(1)}%',
      onChanged: (v) => p.setSequenceStepLoss(index, v) == StepEditResult.ok,
    );
  }

  /// 成品形状卡片的派生信息：净重与形状特征值（居中显示）。
  Widget _statsRow(List<StepStat> stats) {
    return Container(
      padding: const EdgeInsets.only(top: 8),
      decoration: const BoxDecoration(
        border: Border(top: BorderSide(color: AppPalette.hairline)),
      ),
      child: Wrap(
        alignment: WrapAlignment.center,
        spacing: 12,
        runSpacing: 2,
        children: [
          for (final stat in stats)
            Text(
              '${stat.label} ${stat.value}',
              style: AppTextStyles.caption.copyWith(
                color: AppPalette.inkSecondary,
                fontFeatures: AppTextStyles.tabular,
              ),
            ),
        ],
      ),
    );
  }

  /// 单个尺寸输入框：主动尺寸用主色边框与标签标识。
  Widget _field(
    BuildContext context,
    ForgingProvider p,
    ColorScheme cs,
    int field,
    double stepStep, {
    bool compact = false,
  }) {
    var lastResult = StepEditResult.ok;
    return DragNumberField(
      label: p.sequenceStepFieldLabel(index, field),
      value: p.sequenceStepFieldValue(index, field),
      min: p.sequenceStepFieldMin(index, field),
      max: kMaxInputValue,
      unit: 'mm',
      step: stepStep,
      compact: compact,
      decimals: p.displayDecimals,
      onChanged: (v) {
        lastResult = p.setSequenceStepField(index, field, v);
        return lastResult == StepEditResult.ok;
      },
      onRejected: (fromDrag) {
        if (fromDrag) return;
        _showRejectMessage(context, p.sequenceStepShape(index), lastResult);
      },
    );
  }

  /// 输入被拒绝时给出原因提示（拖动时不弹，只做字段标红与震动）。
  void _showRejectMessage(
    BuildContext context,
    StepShape shape,
    StepEditResult result,
  ) {
    final message = result == StepEditResult.invalidValue
        ? '尺寸无效或过小'
        : switch (shape) {
            StepShape.ring => '内外径组合无法满足体积守恒',
            StepShape.stepped => '该段体积已超过总可用体积',
            _ => '该尺寸组合无法满足体积守恒',
          };
    final messenger = ScaffoldMessenger.of(context);
    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(message),
          duration: const Duration(milliseconds: 1600),
          behavior: SnackBarBehavior.floating,
        ),
      );
  }

  /// 变形百分比 + 变形后高径比；无法计算时显示 "-"。
  /// 一行信息：标签左对齐、数值右对齐（标签与数值同字号、同字重）。
  Widget _infoRow(String label, String value) {
    return Row(
      children: [
        Text(
          label,
          maxLines: 1,
          style: AppTextStyles.label.copyWith(
            fontSize: 10.5,
            fontWeight: FontWeight.w600,
            color: AppPalette.inkSecondary,
          ),
        ),
        const SizedBox(width: 4),
        Expanded(
          child: FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerRight,
            child: Text(
              value,
              style: AppTextStyles.numeric(
                size: 10.5,
                color: AppPalette.ink,
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _deleteBackground(ColorScheme cs, Alignment alignment) {
    return Container(
      alignment: alignment,
      padding: const EdgeInsets.symmetric(horizontal: kSpace20),
      decoration: BoxDecoration(
        color: cs.errorContainer,
        borderRadius: BorderRadius.circular(kRadiusCard),
      ),
      child: Icon(Icons.delete_outline, color: cs.onErrorContainer),
    );
  }
}
