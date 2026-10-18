import 'package:flutter/material.dart';

import '../theme/app_experience.dart';
import '../theme/design_tokens.dart';

/// 本软件自带数字小键盘。
///
/// - [showDecimal] 为 true 时 3 列 5 行：数字、[0][·][退格]、整行对号；
/// - 为 false 时恢复 3 列 4 行：数字、[0][退格][对号]。
/// 两种布局总高度一致（屏幕高度的 1/3），行高随行数调整。
class NumberKeypad extends StatelessWidget {
  final ValueChanged<String> onDigit;
  final VoidCallback onDecimal;
  final VoidCallback onBackspace;
  final VoidCallback onConfirm;
  final bool showDecimal;

  const NumberKeypad({
    super.key,
    required this.onDigit,
    required this.onDecimal,
    required this.onBackspace,
    required this.onConfirm,
    this.showDecimal = true,
  });

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final experience = AppExperience.of(context);

    final rows = <Widget>[
      _digitRow(cs, experience, const ['7', '8', '9']),
      _digitRow(cs, experience, const ['4', '5', '6']),
      _digitRow(cs, experience, const ['1', '2', '3']),
    ];
    if (showDecimal) {
      rows.add(
        _row(
          Row(
            children: [
              Expanded(child: _digitButton(cs, experience, '0')),
              const SizedBox(width: 6),
              Expanded(child: _symbolButton(cs, experience, '.', onDecimal)),
              const SizedBox(width: 6),
              Expanded(
                child: _actionButton(
                  experience: experience,
                  background: AppPalette.fillStrong,
                  foreground: AppPalette.inkSecondary,
                  borderColor: AppPalette.hairline,
                  icon: Icons.arrow_back,
                  iconSize: 22,
                  onTap: onBackspace,
                ),
              ),
            ],
          ),
        ),
      );
      rows.add(
        _row(
          SizedBox(
            width: double.infinity,
            child: _actionButton(
              experience: experience,
              background: cs.primary,
              foreground: Colors.white,
              borderColor: cs.primary,
              icon: Icons.check_rounded,
              iconSize: 26,
              onTap: onConfirm,
            ),
          ),
        ),
      );
    } else {
      rows.add(
        _row(
          Row(
            children: [
              Expanded(child: _digitButton(cs, experience, '0')),
              const SizedBox(width: 6),
              Expanded(
                child: _actionButton(
                  experience: experience,
                  background: AppPalette.fillStrong,
                  foreground: AppPalette.inkSecondary,
                  borderColor: AppPalette.hairline,
                  icon: Icons.arrow_back,
                  iconSize: 22,
                  onTap: onBackspace,
                ),
              ),
              const SizedBox(width: 6),
              Expanded(
                child: _actionButton(
                  experience: experience,
                  background: cs.primary,
                  foreground: Colors.white,
                  borderColor: cs.primary,
                  icon: Icons.check_rounded,
                  iconSize: 26,
                  onTap: onConfirm,
                ),
              ),
            ],
          ),
        ),
      );
    }

    return Container(
      decoration: BoxDecoration(
        color: AppPalette.fillStrong,
        borderRadius: BorderRadius.circular(kRadiusCard),
        border: Border.all(color: AppPalette.hairline),
        boxShadow: const [
          BoxShadow(
            color: Color(0x1F101A21),
            blurRadius: 20,
            offset: Offset(0, 8),
          ),
        ],
      ),
      // 底部少留 2：最后一行自带 6 的行间距，使各行格子等高。
      padding: const EdgeInsets.fromLTRB(8, 8, 8, 2),
      child: Column(children: rows),
    );
  }

  /// 一行按键：高度均分，底部留 6 的行间距。
  Widget _row(Widget child) {
    return Expanded(
      child: Padding(
        padding: const EdgeInsets.only(bottom: 6),
        child: child,
      ),
    );
  }

  Widget _digitRow(
    ColorScheme cs,
    AppExperience experience,
    List<String> digits,
  ) {
    return _row(
      Row(
        children: [
          for (var i = 0; i < digits.length; i++) ...[
            if (i > 0) const SizedBox(width: 6),
            Expanded(child: _digitButton(cs, experience, digits[i])),
          ],
        ],
      ),
    );
  }

  Widget _digitButton(
    ColorScheme cs,
    AppExperience experience,
    String digit,
  ) {
    return _symbolButton(cs, experience, digit, () => onDigit(digit));
  }

  /// 数字 / 小数点按键：白底 + 细边。
  Widget _symbolButton(
    ColorScheme cs,
    AppExperience experience,
    String text,
    VoidCallback onTap,
  ) {
    return Material(
      color: AppPalette.surface,
      borderRadius: BorderRadius.circular(kRadiusControl),
      child: InkWell(
        borderRadius: BorderRadius.circular(kRadiusControl),
        onTap: () {
          experience.select();
          onTap();
        },
        child: Container(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(kRadiusControl),
            border: Border.all(color: AppPalette.hairline),
          ),
          child: Center(
            child: Text(
              text,
              style: AppTextStyles.value(
                size: 20,
                color: AppPalette.ink,
              ),
            ),
          ),
        ),
      ),
    );
  }

  /// 底部动作格（退格 / 对号）。
  Widget _actionButton({
    required AppExperience experience,
    required Color background,
    required Color foreground,
    required Color borderColor,
    required IconData icon,
    required double iconSize,
    required VoidCallback onTap,
  }) {
    return Material(
      color: background,
      borderRadius: BorderRadius.circular(kRadiusControl),
      child: InkWell(
        borderRadius: BorderRadius.circular(kRadiusControl),
        onTap: () {
          experience.select();
          onTap();
        },
        child: Container(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(kRadiusControl),
            border: Border.all(color: borderColor),
          ),
          child: Center(
            child: Icon(icon, color: foreground, size: iconSize),
          ),
        ),
      ),
    );
  }
}
