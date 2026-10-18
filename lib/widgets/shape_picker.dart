import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../models/forge_types.dart';
import '../theme/app_constants.dart';
import '../theme/app_experience.dart';
import '../theme/design_tokens.dart';

/// 形状图标：用几何线稿绘制五种卡片形状（方坯/圆坯/板坯/环管/台阶）。
class StepShapeIcon extends StatelessWidget {
  const StepShapeIcon(this.shape, {super.key, this.size = 24, this.color});

  final StepShape shape;
  final double size;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return CustomPaint(
      size: Size.square(size),
      painter: _StepShapePainter(shape, color ?? cs.onSurface),
    );
  }
}

class _StepShapePainter extends CustomPainter {
  _StepShapePainter(this.shape, this.color);

  final StepShape shape;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final scale = size.shortestSide / 24;
    canvas.save();
    canvas.scale(scale);
    final stroke = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.6
      ..strokeJoin = StrokeJoin.round
      ..color = color;
    final fill = Paint()
      ..style = PaintingStyle.fill
      ..color = color.withValues(alpha: 0.16);

    switch (shape) {
      case StepShape.square:
        final rrect = RRect.fromRectAndRadius(
          const Rect.fromLTWH(4, 4, 16, 16),
          const Radius.circular(1.6),
        );
        canvas.drawRRect(rrect, fill);
        canvas.drawRRect(rrect, stroke);
      case StepShape.round:
        canvas.drawCircle(const Offset(12, 12), 8, fill);
        canvas.drawCircle(const Offset(12, 12), 8, stroke);
      case StepShape.plate:
        final rrect = RRect.fromRectAndRadius(
          const Rect.fromLTWH(2.5, 8, 19, 8),
          const Radius.circular(1.6),
        );
        canvas.drawRRect(rrect, fill);
        canvas.drawRRect(rrect, stroke);
      case StepShape.ring:
        final outer = Path()
          ..addOval(Rect.fromCircle(center: const Offset(12, 12), radius: 8.6));
        final inner = Path()
          ..addOval(Rect.fromCircle(center: const Offset(12, 12), radius: 3.8));
        canvas.drawPath(
          Path.combine(PathOperation.difference, outer, inner),
          fill,
        );
        canvas.drawCircle(const Offset(12, 12), 8.6, stroke);
        canvas.drawCircle(const Offset(12, 12), 3.8, stroke);
      case StepShape.stepped:
        final path = Path()
          ..moveTo(7, 4)
          ..lineTo(17, 4)
          ..lineTo(17, 10.5)
          ..lineTo(21, 10.5)
          ..lineTo(21, 20)
          ..lineTo(3, 20)
          ..lineTo(3, 10.5)
          ..lineTo(7, 10.5)
          ..close();
        canvas.drawPath(path, fill);
        canvas.drawPath(path, stroke);
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(_StepShapePainter oldDelegate) =>
      oldDelegate.shape != shape || oldDelegate.color != color;
}

/// 卡片最左侧的形状按钮：只显示当前形状，点击弹出 2×3 选择框。
class StepShapeButton extends StatefulWidget {
  const StepShapeButton({
    super.key,
    required this.shape,
    required this.onSelected,
    this.width = 56,
    this.height = 56,
  });

  final StepShape shape;
  final ValueChanged<StepShape> onSelected;
  final double width;
  final double height;

  @override
  State<StepShapeButton> createState() => _StepShapeButtonState();
}

class _StepShapeButtonState extends State<StepShapeButton> {
  final GlobalKey _anchorKey = GlobalKey();

  Future<void> _open() async {
    final box = _anchorKey.currentContext?.findRenderObject() as RenderBox?;
    if (box == null || !box.hasSize) return;
    final rect = box.localToGlobal(Offset.zero) & box.size;
    final selected = await showStepShapePicker(
      context,
      anchor: rect,
      current: widget.shape,
    );
    if (!mounted) return;
    if (selected != null && selected != widget.shape) {
      AppExperience.of(context).select();
      widget.onSelected(selected);
    }
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Tooltip(
      message: '选择形状',
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: _open,
        child: Container(
          key: _anchorKey,
          width: widget.width,
          height: widget.height,
          decoration: BoxDecoration(
            color: AppPalette.fill,
            borderRadius: BorderRadius.circular(kRadiusControl),
            border: Border.all(color: AppPalette.hairline),
          ),
          child: Center(
            child: StepShapeIcon(
              widget.shape,
              size: 24,
              color: cs.primary,
            ),
          ),
        ),
      ),
    );
  }
}

/// 在 [anchor] 附近弹出形状选择框（空间不足时改向上弹出）。
Future<StepShape?> showStepShapePicker(
  BuildContext context, {
  required Rect anchor,
  required StepShape current,
}) async {
  final media = MediaQuery.of(context);
  final experience = AppExperience.of(context);
  final size = media.size;
  final padding = media.padding;
  const width = 252.0;
  const height = 180.0;
  const gap = 6.0;
  const margin = 8.0;

  final minTop = margin + padding.top;
  final maxTop = size.height - height - margin - padding.bottom;
  var top = anchor.bottom + gap;
  if (top > maxTop) top = anchor.top - gap - height;
  top = top.clamp(minTop, math.max(minTop, maxTop)).toDouble();

  var left = anchor.center.dx - width / 2;
  left = left
      .clamp(margin, math.max(margin, size.width - width - margin))
      .toDouble();

  final selected = await showGeneralDialog<StepShape>(
    context: context,
    barrierDismissible: true,
    barrierLabel: '选择形状',
    barrierColor: Colors.transparent,
    transitionDuration: experience.motion(
      context,
      const Duration(milliseconds: 150),
    ),
    pageBuilder: (dialogContext, _, _) => Stack(
      children: [
        Positioned(
          left: left,
          top: top,
          width: width,
          height: height,
          child: _ShapePickerGrid(
            current: current,
            onSelected: (shape) => Navigator.of(dialogContext).pop(shape),
          ),
        ),
      ],
    ),
    transitionBuilder: (context, animation, _, child) => FadeTransition(
      opacity: animation.drive(CurveTween(curve: Curves.easeOut)),
      child: child,
    ),
  );
  return selected;
}

/// 2 行 3 列的形状选择框，右下角预留给后续形状。
class _ShapePickerGrid extends StatelessWidget {
  const _ShapePickerGrid({required this.current, required this.onSelected});

  final StepShape current;
  final ValueChanged<StepShape> onSelected;

  @override
  Widget build(BuildContext context) {
    return Material(
      elevation: 12,
      shadowColor: const Color(0x33101A21),
      color: AppPalette.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(kRadiusCard),
        side: const BorderSide(color: AppPalette.hairline),
      ),
      clipBehavior: Clip.antiAlias,
      child: Padding(
        padding: const EdgeInsets.all(6),
        child: Column(
          children: [
            for (var row = 0; row < 2; row++) ...[
              if (row > 0) const SizedBox(height: 6),
              Expanded(
                child: Row(
                  children: [
                    for (var col = 0; col < 3; col++) ...[
                      if (col > 0) const SizedBox(width: 6),
                      Expanded(child: _cell(context, row * 3 + col)),
                    ],
                  ],
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _cell(BuildContext context, int index) {
    if (index >= kStepShapeOptions.length) return const SizedBox.shrink();
    final cs = Theme.of(context).colorScheme;
    final shape = kStepShapeOptions[index];
    final selected = shape == current;
    return InkWell(
      borderRadius: BorderRadius.circular(kRadiusControl),
      onTap: () => onSelected(shape),
      child: Container(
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
              size: 24,
              color: selected ? cs.primary : AppPalette.inkTertiary,
            ),
            const SizedBox(height: kSpace4),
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
}
