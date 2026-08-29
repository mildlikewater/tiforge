import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import '../models/forging_provider.dart';
import '../theme/app_constants.dart';
import 'drag_number_field.dart';
import 'shape_toggle.dart';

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
          style: TextStyle(color: Colors.grey, fontSize: 13),
        ),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _BaseSummary(p),
        const SizedBox(height: kSpace12),
        for (var i = 0; i < steps.length; i++) ...[
          _StepCard(index: i, step: steps[i]),
          const SizedBox(height: kSpace10),
        ],
        if (steps.isEmpty)
          const Padding(
            padding: EdgeInsets.symmetric(vertical: kSpace10),
            child: Center(
              child: Text(
                '点击下方加号新增一步',
                style: TextStyle(color: Colors.grey, fontSize: 12),
              ),
            ),
          ),
        Row(
          children: [
            IconButton(
              onPressed: p.canUndo ? p.undo : null,
              tooltip: '撤销',
              icon: const Icon(Icons.undo),
            ),
            IconButton(
              onPressed: p.canRedo ? p.redo : null,
              tooltip: '重做',
              icon: const Icon(Icons.redo),
            ),
            const SizedBox(width: kSpace8),
            Expanded(child: _AddButton(onPressed: p.addSequenceStep)),
          ],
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
      padding: const EdgeInsets.symmetric(horizontal: kSpace12, vertical: kSpace8),
      decoration: surfaceBoxDecoration(cs, radius: kRadius14),
      child: Row(
        children: [
          Icon(
            p.isSquare ? Icons.square_outlined : Icons.circle_outlined,
            size: 18,
            color: cs.primary,
          ),
          const SizedBox(width: kSpace8),
          Expanded(
            child: Text(
              '毛坯：${p.isSquare ? '边长' : '直径'} ${p.sideOrDiameter.toStringAsFixed(0)} mm　长度 ${p.length.toStringAsFixed(0)} mm',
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
    final isSq = p.sequenceStepIsSquare(index);
    final sideLabel = isSq ? '边长' : '直径';
    final label = p.sequenceStepLabel(index);
    final deformation = p.sequenceStepDeformation(index);
    final aspectRatio = p.sequenceStepAspectRatio(index);
    final stepStep = p.sliderStep.toDouble();

    return Dismissible(
      key: ValueKey(step.id),
      direction: DismissDirection.horizontal,
      onDismissed: (_) => p.removeSequenceStep(index),
      background: _deleteBackground(cs, Alignment.centerLeft),
      secondaryBackground: _deleteBackground(cs, Alignment.centerRight),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: kSpace10, vertical: kSpace10),
        decoration: BoxDecoration(
          color: cs.surface,
          borderRadius: BorderRadius.circular(kRadius16),
          border: Border.all(
            color: cs.outlineVariant.withAlpha(100),
            width: 1.3,
          ),
          boxShadow: [
            BoxShadow(
              color: cs.shadow.withAlpha(16),
              blurRadius: 6,
              offset: const Offset(0, 2),
            ),
          ],
        ),
        child: Row(
          children: [
            SizedBox(
              width: 30,
              child: Text(
                label,
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                  color: label == '-' ? cs.outline : cs.onSurface,
                ),
              ),
            ),
            const SizedBox(width: kSpace6),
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
            const SizedBox(width: kSpace8),
            Expanded(
              flex: 3,
              child: DragNumberField(
                label: sideLabel,
                value: p.sequenceStepSide(index),
                min: kMinInputValue,
                max: kMaxInputValue,
                unit: 'mm',
                step: stepStep,
                onChanged: (v) => p.setSequenceStepSide(index, v),
              ),
            ),
            const SizedBox(width: kSpace8),
            Expanded(
              flex: 3,
              child: DragNumberField(
                label: '长度',
                value: step.length,
                min: kMinInputValue,
                max: kMaxInputValue,
                unit: 'mm',
                step: stepStep,
                onChanged: (v) => p.setSequenceStepLength(index, v),
              ),
            ),
            const SizedBox(width: kSpace8),
            // 右侧两行：变形百分比 + 变形后高径比（长度/等效直径）
            SizedBox(
              width: 64,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(
                      '变形 ${(deformation.abs() * 100).toStringAsFixed(0)}%',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: cs.onSurfaceVariant,
                      ),
                    ),
                  ),
                  const SizedBox(height: kSpace2),
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(
                      '高径比 ${aspectRatio.toStringAsFixed(2)}',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w500,
                        color: cs.outline,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _deleteBackground(ColorScheme cs, Alignment alignment) {
    return Container(
      alignment: alignment,
      padding: const EdgeInsets.symmetric(horizontal: kSpace20),
      decoration: BoxDecoration(
        color: cs.errorContainer,
        borderRadius: BorderRadius.circular(kRadius16),
      ),
      child: Icon(Icons.delete_outline, color: cs.onErrorContainer),
    );
  }
}

class _AddButton extends StatelessWidget {
  final VoidCallback onPressed;

  const _AddButton({required this.onPressed});

  @override
  Widget build(BuildContext context) {
    return FilledButton.tonalIcon(
      onPressed: onPressed,
      icon: const Icon(Icons.add),
      label: const Text('新增一步'),
      style: FilledButton.styleFrom(
        minimumSize: const Size.fromHeight(48),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(kRadius14)),
      ),
    );
  }
}
