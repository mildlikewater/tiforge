import 'dart:ui' show ImageFilter;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

/// 胶囊导航项。
class FloatingNavItem {
  const FloatingNavItem({required this.icon, required this.label});

  final IconData icon;
  final String label;
}

/// 悬浮胶囊底部导航：类似液态玻璃的横向圆角矩形，
/// 浮动于屏幕最底部并留出间隙，内含若干选项，选中项带滑动指示器。
class FloatingNavBar extends StatelessWidget {
  const FloatingNavBar({
    super.key,
    required this.items,
    required this.selectedIndex,
    required this.onSelected,
  });

  final List<FloatingNavItem> items;
  final int selectedIndex;
  final ValueChanged<int> onSelected;

  /// 单个选项宽度（自适应内容宽度 = 选项数 × 宽度 + 内边距）。
  static const double itemWidth = 76;
  static const double barHeight = 56;
  static const double bottomGap = 12;
  static const double radius = 28;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final bottomInset = MediaQuery.paddingOf(context).bottom;

    // 固定总高度：Scaffold 需要以此确定 bottomNavigationBar 槽位高度，
    // 避免 SafeArea/Center 在宽松约束下扩展到整屏（会把 bar 高度注入 body 的
    // MediaQuery，导致内容被压缩）。
    return SizedBox(
      height: bottomInset + bottomGap + barHeight,
      width: double.infinity,
      child: Align(
        alignment: Alignment.bottomCenter,
        child: Padding(
          padding: EdgeInsets.only(bottom: bottomInset + bottomGap),
          child: Container(
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(radius),
              boxShadow: [
                BoxShadow(
                  color: cs.shadow.withValues(alpha: isDark ? 0.45 : 0.18),
                  blurRadius: 24,
                  offset: const Offset(0, 10),
                ),
              ],
            ),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(radius),
              child: BackdropFilter(
                filter: ImageFilter.blur(sigmaX: 22, sigmaY: 22),
                child: Container(
                  height: barHeight,
                  decoration: BoxDecoration(
                    color: isDark
                        ? cs.surfaceContainerHigh.withValues(alpha: 0.62)
                        : cs.surface.withValues(alpha: 0.72),
                    border: Border.all(
                      color: isDark
                          ? Colors.white.withValues(alpha: 0.16)
                          : cs.outlineVariant.withValues(alpha: 0.5),
                      width: 0.8,
                    ),
                  ),
                  child: Stack(
                    children: [
                      // 滑动指示器：整块圆角胶囊，随选中项左右滑动
                      AnimatedAlign(
                        duration: const Duration(milliseconds: 350),
                        curve: Curves.easeOutCubic,
                        alignment: _alignmentForIndex(
                          selectedIndex,
                          items.length,
                        ),
                        child: Container(
                          width: itemWidth,
                          height: barHeight - 12,
                          decoration: BoxDecoration(
                            color: cs.primary.withValues(
                              alpha: isDark ? 0.32 : 0.16,
                            ),
                            borderRadius: BorderRadius.circular(radius - 4),
                          ),
                        ),
                      ),
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          for (var i = 0; i < items.length; i++)
                            _item(context, i),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _item(BuildContext context, int index) {
    final item = items[index];
    final cs = Theme.of(context).colorScheme;
    final selected = index == selectedIndex;

    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () {
        HapticFeedback.selectionClick();
        onSelected(index);
      },
      child: SizedBox(
        width: itemWidth,
        height: barHeight,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              item.icon,
              size: 22,
              color: selected ? cs.primary : cs.onSurfaceVariant,
            ),
            const SizedBox(height: 2),
            Text(
              item.label,
              style: TextStyle(
                fontSize: 11,
                fontWeight: selected ? FontWeight.w600 : FontWeight.w400,
                color: selected ? cs.primary : cs.onSurfaceVariant,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Alignment _alignmentForIndex(int index, int total) {
    if (total <= 1) return Alignment.center;
    return Alignment(-1.0 + 2.0 * index / (total - 1), 0);
  }
}
