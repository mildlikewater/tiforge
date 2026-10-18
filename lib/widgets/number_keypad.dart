import 'package:flutter/material.dart';
import '../theme/app_experience.dart';

/// 本软件自带数字小键盘：3 列 5 排，包含 0-9、小数点、红色退格与绿色对号。
/// 按计算器习惯排列（数字从下往上增大），末尾两行为 [0][·][退格] 与整行对号；
/// 总高度与旧版一致，行高相应压缩，保证与数字行等高。
class NumberKeypad extends StatelessWidget {
  final ValueChanged<String> onDigit;
  final VoidCallback onDecimal;
  final VoidCallback onBackspace;
  final VoidCallback onConfirm;

  const NumberKeypad({
    super.key,
    required this.onDigit,
    required this.onDecimal,
    required this.onBackspace,
    required this.onConfirm,
  });

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final experience = AppExperience.of(context);

    return Material(
      elevation: 12,
      borderRadius: BorderRadius.circular(16),
      color: cs.surfaceContainerHighest.withAlpha(255),
      // 底部少留 2：最后一行自带 6 的行间距，使各行格子等高且四周留白均匀。
      child: Padding(
        padding: const EdgeInsets.fromLTRB(8, 8, 8, 2),
        child: Column(
          children: [
            _digitRow(cs, experience, const ['7', '8', '9']),
            _digitRow(cs, experience, const ['4', '5', '6']),
            _digitRow(cs, experience, const ['1', '2', '3']),
            _row(
              Row(
                children: [
                  Expanded(child: _digitButton(cs, experience, '0')),
                  const SizedBox(width: 6),
                  Expanded(
                    child: _symbolButton(
                      cs,
                      experience,
                      '.',
                      onDecimal,
                    ),
                  ),
                  const SizedBox(width: 6),
                  Expanded(
                    child: _actionButton(
                      experience: experience,
                      color: Colors.red.shade600,
                      icon: Icons.arrow_back,
                      iconSize: 24,
                      onTap: onBackspace,
                    ),
                  ),
                ],
              ),
            ),
            _row(
              SizedBox(
                width: double.infinity,
                child: _actionButton(
                  experience: experience,
                  color: Colors.green.shade600,
                  icon: Icons.check_rounded,
                  iconSize: 30,
                  onTap: onConfirm,
                ),
              ),
            ),
          ],
        ),
      ),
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

  /// 数字 / 小数点按键：同样的底色与尺寸。
  Widget _symbolButton(
    ColorScheme cs,
    AppExperience experience,
    String text,
    VoidCallback onTap,
  ) {
    return Material(
      color: cs.surface,
      borderRadius: BorderRadius.circular(12),
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: () {
          experience.select();
          onTap();
        },
        child: Center(
          child: Text(
            text,
            style: TextStyle(
              fontSize: 22,
              fontWeight: FontWeight.w600,
              color: cs.onSurface,
            ),
          ),
        ),
      ),
    );
  }

  /// 底部动作格（退格 / 对号）：纯色底 + 白色图标。
  Widget _actionButton({
    required AppExperience experience,
    required Color color,
    required IconData icon,
    required double iconSize,
    required VoidCallback onTap,
  }) {
    return Material(
      color: color,
      borderRadius: BorderRadius.circular(12),
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: () {
          experience.select();
          onTap();
        },
        child: Center(
          child: Icon(icon, color: Colors.white, size: iconSize),
        ),
      ),
    );
  }
}
