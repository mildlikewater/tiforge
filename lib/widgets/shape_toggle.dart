import 'package:flutter/material.dart';

/// 紧凑的方/圆切换：控件较小，点击左右任意一侧都进行切换。
class ShapeToggle extends StatelessWidget {
  final bool isSquare;
  final VoidCallback onToggle;
  final double width;
  final double height;
  final double iconSize;

  const ShapeToggle({
    super.key,
    required this.isSquare,
    required this.onToggle,
    this.width = 56,
    this.height = 28,
    this.iconSize = 14,
  });

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;

    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onToggle,
      child: Container(
        width: width,
        height: height,
        decoration: BoxDecoration(
          color: cs.surfaceContainerHighest,
          borderRadius: BorderRadius.circular(height / 2),
        ),
        child: Stack(
          alignment: Alignment.center,
          children: [
            AnimatedAlign(
              duration: const Duration(milliseconds: 300),
              curve: Curves.elasticOut,
              alignment: isSquare ? Alignment.centerLeft : Alignment.centerRight,
              child: SizedBox(
                width: width / 2,
                height: height,
                child: Center(
                  child: Container(
                    width: width / 2 - 4,
                    height: height - 4,
                    decoration: BoxDecoration(
                      color: cs.primary,
                      borderRadius: BorderRadius.circular((height - 4) / 2),
                    ),
                  ),
                ),
              ),
            ),
            Row(
              children: [
                SizedBox(
                  width: width / 2,
                  child: Center(
                    child: Icon(
                      Icons.square_outlined,
                      size: iconSize,
                      color: isSquare ? cs.onPrimary : cs.onSurfaceVariant,
                    ),
                  ),
                ),
                SizedBox(
                  width: width / 2,
                  child: Center(
                    child: Icon(
                      Icons.circle_outlined,
                      size: iconSize,
                      color: !isSquare ? cs.onPrimary : cs.onSurfaceVariant,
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
