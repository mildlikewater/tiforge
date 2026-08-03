import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import '../models/forging_provider.dart';
import 'drag_number_field.dart';
import 'shape_toggle.dart';

/// 镦拔序列计算面板（单次/两墩两拔/三墩三拔共用）。
/// 数字支持单击输入和长按后上下拖动调节。
class SequencePanel extends StatelessWidget {
  const SequencePanel({super.key});

  @override
  Widget build(BuildContext context) {
    final p = context.watch<ForgingProvider>();
    final steps = p.sequenceSteps;

    if (steps.isEmpty) {
      return const Center(
        child: Text(
          '请输入毛坯参数后开始计算',
          style: TextStyle(color: Colors.grey, fontSize: 13),
        ),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _BaseSummary(p),
        const SizedBox(height: 12),
        LayoutBuilder(
          builder: (context, constraints) {
            final cardW = (constraints.maxWidth - 12) / 2;
            return Wrap(
              spacing: 12,
              runSpacing: 12,
              children: [
                for (var i = 0; i < steps.length; i++)
                  SizedBox(
                    width: cardW,
                    child: _StepCard(index: i, step: steps[i]),
                  ),
              ],
            );
          },
        ),
        const SizedBox(height: 8),
        const Center(
          child: Text(
            '单击输入数字，长按约 0.7s 后上下滑动调节',
            style: TextStyle(fontSize: 11, color: Colors.grey),
          ),
        ),
      ],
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
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: cs.surfaceContainerHighest.withAlpha(80),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: cs.outlineVariant.withAlpha(120), width: 1.2),
      ),
      child: Row(
        children: [
          Icon(
            p.isSquare ? Icons.square_outlined : Icons.circle_outlined,
            size: 18,
            color: cs.primary,
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              '毛坯：${p.isSquare ? '边长' : '直径'} ${p.displaySideOrDiameter().toStringAsFixed(0)} mm　长度 ${p.displayLength().toStringAsFixed(0)} mm',
              style: TextStyle(fontSize: 12, color: cs.onSurfaceVariant),
            ),
          ),
          Text(
            '${formatWeightText(p.displayWeightForUnit())} ${p.weightUnitLabel}',
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: cs.onSurface,
            ),
          ),
        ],
      ),
    );
  }
}

class _StepCard extends StatelessWidget {
  final int index;
  final ForgingSequenceStep step;

  const _StepCard({required this.index, required this.step});

  @override
  Widget build(BuildContext context) {
    final p = context.watch<ForgingProvider>();
    final cs = Theme.of(context).colorScheme;

    final k = step.k;
    final kOk = k >= p.kWarningLow && k <= p.kWarningHigh;
    final isSq = p.sequenceStepIsSquare(index);
    final sideLabel = isSq ? '边长' : '直径';
    final valid = p.sequenceStepRangeValid(index);
    final stepStep = p.sliderStep.toDouble();

    return Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: cs.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: cs.outlineVariant.withAlpha(100), width: 1.3),
        boxShadow: [
          BoxShadow(
            color: cs.shadow.withAlpha(16),
            blurRadius: 6,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  '${index + 1} ${step.isUpsetting ? '镦粗' : '拔长'}',
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                    color: cs.onSurface,
                  ),
                ),
              ),
              ShapeToggle(
                isSquare: isSq,
                onToggle: () {
                  HapticFeedback.lightImpact();
                  p.setSequenceStepShape(
                    index,
                    isSq ? ShapeType.round : ShapeType.square,
                  );
                },
              ),
            ],
          ),
          const SizedBox(height: 6),
          Row(
            children: [
              if (!kOk) ...[
                Icon(Icons.warning_amber_rounded, size: 14, color: cs.error),
                const SizedBox(width: 3),
              ],
              Text(
                'K=${k.toStringAsFixed(2)}',
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: kOk ? cs.onSurfaceVariant : cs.error,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: DragNumberField(
                  label: sideLabel,
                  value: p.sequenceStepSide(index),
                  min: p.sequenceStepSideMin(index),
                  max: p.sequenceStepSideMax(index),
                  unit: 'mm',
                  step: stepStep,
                  enabled: valid,
                  onChanged: (v) => p.setSequenceStepSide(index, v),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: DragNumberField(
                  label: '长度',
                  value: step.length,
                  min: p.sequenceStepLengthMin(index),
                  max: p.sequenceStepLengthMax(index),
                  unit: 'mm',
                  step: stepStep,
                  enabled: valid,
                  onChanged: (v) => p.setSequenceStepLength(index, v),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
