import 'package:flutter/material.dart';

import '../theme/app_experience.dart';
import '../theme/design_tokens.dart';

/// 统一分段选择：浅色轨道，选中段为淡主色底 + 主色细边 + 主色文字。
class SegmentedToggle<T> extends StatelessWidget {
  final T value;
  final List<T> options;
  final String Function(T) labelFormatter;
  final ValueChanged<T> onChanged;

  const SegmentedToggle({
    super.key,
    required this.value,
    required this.options,
    required this.labelFormatter,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final experience = AppExperience.of(context);

    return Container(
      height: 44,
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(
        color: AppPalette.fillStrong,
        borderRadius: BorderRadius.circular(kRadiusControl),
        border: Border.all(color: AppPalette.hairline),
      ),
      child: Row(
        children: [
          for (var i = 0; i < options.length; i++)
            Expanded(
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: () {
                  if (options[i] == value) return;
                  experience.light();
                  onChanged(options[i]);
                },
                child: AnimatedContainer(
                  duration: experience.motion(
                    context,
                    const Duration(milliseconds: 150),
                  ),
                  margin: const EdgeInsets.symmetric(horizontal: 2),
                  decoration: BoxDecoration(
                    color: options[i] == value
                        ? appTint(cs.primary)
                        : Colors.transparent,
                    borderRadius: BorderRadius.circular(9),
                    border: Border.all(
                      color: options[i] == value
                          ? cs.primary
                          : Colors.transparent,
                    ),
                  ),
                  child: Center(
                    child: Text(
                      labelFormatter(options[i]),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: options[i] == value
                            ? FontWeight.w600
                            : FontWeight.w400,
                        color: options[i] == value
                            ? cs.primary
                            : AppPalette.inkSecondary,
                      ),
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
