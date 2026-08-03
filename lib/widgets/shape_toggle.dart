import 'package:flutter/material.dart';
import '../models/forging_provider.dart';

/// 紧凑的方/圆切换：点击哪一边就选中哪一边。
class ShapeToggle extends StatelessWidget {
  final bool isSquare;
  final ValueChanged<ShapeType> onSelect;
  final double width;
  final double height;
  final double iconSize;

  const ShapeToggle({
    super.key,
    required this.isSquare,
    required this.onSelect,
    this.width = 56,
    this.height = 28,
    this.iconSize = 14,
  });

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;

    return Container(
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
              _half(
                cs: cs,
                selected: isSquare,
                icon: Icons.square_outlined,
                onTap: () => onSelect(ShapeType.square),
              ),
              _half(
                cs: cs,
                selected: !isSquare,
                icon: Icons.circle_outlined,
                onTap: () => onSelect(ShapeType.round),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _half({
    required ColorScheme cs,
    required bool selected,
    required IconData icon,
    required VoidCallback onTap,
  }) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: SizedBox(
        width: width / 2,
        height: double.infinity,
        child: Center(
          child: Icon(
            icon,
            size: iconSize,
            color: selected ? cs.onPrimary : cs.onSurfaceVariant,
          ),
        ),
      ),
    );
  }
}
