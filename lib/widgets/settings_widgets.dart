import 'package:flutter/material.dart';
import '../theme/app_constants.dart';
import '../theme/app_experience.dart';

/// 分段选择组件，点击某一段即选中该段。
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
    final n = options.length;
    final selectedIndex = options.indexOf(value).clamp(0, n - 1);

    return Container(
      height: 36,
      decoration: surfaceBoxDecoration(
        cs,
        radius: kRadius14,
        colorAlpha: 255,
        borderAlpha: 128,
        borderWidth: 1.5,
      ),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final segW = constraints.maxWidth / n;

          return Stack(
            alignment: Alignment.center,
            children: [
              AnimatedAlign(
                duration: experience.motion(
                  context,
                  const Duration(milliseconds: 400),
                ),
                curve: Curves.elasticOut,
                alignment: _alignmentForIndex(selectedIndex, n),
                child: Container(
                  width: segW,
                  height: 36,
                  decoration: BoxDecoration(
                    color: cs.primary,
                    borderRadius: BorderRadius.circular(kRadius14),
                  ),
                ),
              ),
              Row(
                children: List.generate(n, (i) {
                  final selected = i == selectedIndex;
                  return Expanded(
                    child: GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onTap: () {
                        experience.light();
                        onChanged(options[i]);
                      },
                      child: SizedBox(
                        height: double.infinity,
                        child: Center(
                          child: AnimatedDefaultTextStyle(
                            duration: experience.motion(
                              context,
                              const Duration(milliseconds: 250),
                            ),
                            style: DefaultTextStyle.of(context).style.copyWith(
                              fontSize: selected ? 15 : 13,
                              fontWeight: selected
                                  ? FontWeight.w700
                                  : FontWeight.w400,
                              color: selected
                                  ? cs.onPrimary
                                  : cs.onSurfaceVariant,
                            ),
                            child: Text(labelFormatter(options[i])),
                          ),
                        ),
                      ),
                    ),
                  );
                }),
              ),
            ],
          );
        },
      ),
    );
  }

  Alignment _alignmentForIndex(int index, int total) {
    if (total <= 1) return Alignment.center;
    final x = -1.0 + (2.0 * index / (total - 1));
    return Alignment(x, 0);
  }
}
