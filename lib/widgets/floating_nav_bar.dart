import 'dart:ui' show ImageFilter;
import 'package:flutter/material.dart';
import '../theme/app_experience.dart';

/// 胶囊导航项。
class FloatingNavItem {
  const FloatingNavItem({required this.icon, required this.label});

  final IconData icon;
  final String label;
}

/// 悬浮胶囊底部导航：类似液态玻璃的横向圆角矩形，
/// 宽度为屏幕宽度的 60%、水平居中，浮动于屏幕最底部并留出间隙。
/// 内含若干选项，选中项带滑动指示器；指示器与外圈统一内缩，
/// 圆弧与外圈同心。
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

  /// 胶囊高度（外圈圆角取半高，呈全圆头）。
  static const double barHeight = 50;

  /// 胶囊与屏幕底边的间隙。
  static const double bottomGap = 8;

  /// 外圈圆角（= barHeight / 2，全圆头）。
  static const double radius = 25;

  /// 指示器相对外圈的统一内缩量（保证圆弧同心，越小越贴近外圈）。
  static const double indicatorInset = 4;

  /// 胶囊宽度占屏幕宽度的比例（当前 60%，居中）。
  static const double capsuleWidthRatio = 0.60;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final experience = AppExperience.of(context);
    final bottomInset = MediaQuery.paddingOf(context).bottom;
    final capsuleWidth = MediaQuery.sizeOf(context).width * capsuleWidthRatio;
    final itemWidth = capsuleWidth / items.length;

    // 固定总高度：Scaffold 需要以此确定 bottomNavigationBar 槽位高度，
    // 避免内部 Align/Container 在宽松约束下扩展到整屏（会把 bar 高度注入
    // body 的 MediaQuery，导致内容被压缩）。
    return SizedBox(
      height: bottomInset + bottomGap + barHeight,
      width: double.infinity,
      child: Align(
        alignment: Alignment.bottomCenter,
        child: Padding(
          padding: EdgeInsets.only(bottom: bottomInset + bottomGap),
          child: Container(
            width: capsuleWidth,
            height: barHeight,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(radius),
              boxShadow: [
                BoxShadow(
                  color: cs.shadow.withValues(alpha: isDark ? 0.5 : 0.2),
                  blurRadius: 24,
                  offset: const Offset(0, 10),
                ),
              ],
            ),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(radius),
              child: BackdropFilter(
                filter: ImageFilter.blur(sigmaX: 16, sigmaY: 16),
                child: Container(
                  decoration: BoxDecoration(
                    // 高透明度 + 模糊，呈现接近液态玻璃的透亮质感。
                    // 不使用 Border.all：细边框在圆角裁剪处会被切掉一半，
                    // 叠加模糊抗锯齿后出现不连续轮廓（深色模式更明显）。
                    color: isDark
                        ? cs.surfaceContainerHigh.withValues(alpha: 0.3)
                        : cs.surfaceContainerHighest.withValues(alpha: 0.2),
                  ),
                  child: Stack(
                    children: [
                      // 滑动指示器：与外圈统一内缩（同心弧），随选中项左右滑动
                      AnimatedAlign(
                        duration: experience.motion(
                          context,
                          const Duration(milliseconds: 350),
                        ),
                        curve: Curves.easeOutCubic,
                        alignment: _alignmentForIndex(
                          selectedIndex,
                          items.length,
                        ),
                        child: SizedBox(
                          width: itemWidth,
                          height: barHeight,
                          child: Padding(
                            padding: const EdgeInsets.all(indicatorInset),
                            child: Container(
                              decoration: BoxDecoration(
                                color: cs.primary.withValues(
                                  alpha: isDark ? 0.32 : 0.18,
                                ),
                                borderRadius: BorderRadius.circular(
                                  radius - indicatorInset,
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                      Row(
                        children: [
                          for (var i = 0; i < items.length; i++)
                            Expanded(child: _item(context, i)),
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
        AppExperience.of(context).select();
        onSelected(index);
      },
      child: SizedBox(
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
