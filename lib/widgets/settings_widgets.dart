import 'package:flutter/material.dart';

import '../theme/app_experience.dart';
import '../theme/design_tokens.dart';

/// 一行选项：每个选项是独立的 56 高格子（填充 + 细边），选中项
/// 淡主色底 + 主色细边 + 主色文字；不再使用大轨道套小滑块。
class SegmentedToggle<T> extends StatelessWidget {
  final T value;
  final List<T> options;
  final String Function(T) labelFormatter;
  final ValueChanged<T> onChanged;

  /// 格子高度：设置页用 44，毛坯条件等处用 56 与输入卡片一致。
  final double height;

  const SegmentedToggle({
    super.key,
    required this.value,
    required this.options,
    required this.labelFormatter,
    required this.onChanged,
    this.height = 44,
  });

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;

    return Row(
      children: [
        for (var i = 0; i < options.length; i++) ...[
          if (i > 0) const SizedBox(width: 6),
          Expanded(child: _cell(context, cs, options[i])),
        ],
      ],
    );
  }

  Widget _cell(BuildContext context, ColorScheme cs, T option) {
    final selected = option == value;
    final experience = AppExperience.of(context);

    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () {
        if (selected) return;
        experience.light();
        onChanged(option);
      },
      child: AnimatedContainer(
        duration: experience.motion(
          context,
          const Duration(milliseconds: 150),
        ),
        height: height,
        decoration: BoxDecoration(
          color: selected ? appTint(cs.primary) : AppPalette.surface,
          borderRadius: BorderRadius.circular(kRadiusControl),
          border: Border.all(
            color: selected ? cs.primary : AppPalette.hairline,
            width: selected ? 1.2 : 1,
          ),
        ),
        child: Center(
          child: Text(
            labelFormatter(option),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 13,
              fontWeight: selected ? FontWeight.w600 : FontWeight.w400,
              color: selected ? cs.primary : AppPalette.inkSecondary,
            ),
          ),
        ),
      ),
    );
  }
}
