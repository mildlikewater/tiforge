import 'package:flutter/material.dart';

import '../theme/app_experience.dart';
import '../theme/design_tokens.dart';

/// 胶囊导航项。
class FloatingNavItem {
  const FloatingNavItem({required this.icon, required this.label});

  final IconData icon;
  final String label;
}

/// 扁平胶囊底部导航：白底 + 1px 细边 + 轻阴影，宽度为屏幕 60% 居中。
/// 选中项是淡主色胶囊，不再使用毛玻璃 / 半透明效果。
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

  /// 指示器相对外圈的统一内缩量（保证圆弧同心）。
  static const double indicatorInset = 4;

  /// 胶囊宽度占屏幕宽度的比例（当前 60%，居中）。
  static const double capsuleWidthRatio = 0.60;

  /// 胶囊本体的 Key（测试用）。
  static const Key capsuleKey = ValueKey('navCapsule');

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final experience = AppExperience.of(context);
    final bottomInset = MediaQuery.paddingOf(context).bottom;
    final capsuleWidth = MediaQuery.sizeOf(context).width * capsuleWidthRatio;
    final itemWidth = capsuleWidth / items.length;

    // 固定总高度：Scaffold 需要以此确定 bottomNavigationBar 槽位高度，
    // 避免内部 Align/Container 在宽松约束下扩展到整屏。
    return SizedBox(
      height: bottomInset + bottomGap + barHeight,
      width: double.infinity,
      child: Align(
        alignment: Alignment.bottomCenter,
        child: Padding(
          padding: EdgeInsets.only(bottom: bottomInset + bottomGap),
          child: Container(
            key: capsuleKey,
            width: capsuleWidth,
            height: barHeight,
            decoration: BoxDecoration(
              color: AppPalette.surface,
              borderRadius: BorderRadius.circular(radius),
              border: Border.all(color: AppPalette.hairline),
              boxShadow: const [
                BoxShadow(
                  color: Color(0x1A101A21),
                  blurRadius: 16,
                  offset: Offset(0, 6),
                ),
              ],
            ),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(radius),
              child: Stack(
                children: [
                  // 选中指示器：与外圈统一内缩，随选中项左右滑动。
                  AnimatedAlign(
                    duration: experience.motion(
                      context,
                      const Duration(milliseconds: 250),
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
                            color: appTint(cs.primary),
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
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              item.icon,
              size: 20,
              color: selected ? cs.primary : AppPalette.inkTertiary,
            ),
            const SizedBox(height: 2),
            Text(
              item.label,
              style: TextStyle(
                fontSize: 10,
                fontWeight: selected ? FontWeight.w600 : FontWeight.w400,
                color: selected ? cs.primary : AppPalette.inkTertiary,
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
