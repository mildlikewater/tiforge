import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

/// 本软件自带数字小键盘：3 列 4 排，包含 0-9、红色退格与绿色对号。
/// 按计算器习惯排列（数字从下往上增大），底部一行为 0 / 退格 / 对号三格等宽。
class NumberKeypad extends StatelessWidget {
  final ValueChanged<String> onDigit;
  final VoidCallback onBackspace;
  final VoidCallback onConfirm;

  const NumberKeypad({
    super.key,
    required this.onDigit,
    required this.onBackspace,
    required this.onConfirm,
  });

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;

    return Material(
      elevation: 12,
      borderRadius: BorderRadius.circular(16),
      color: cs.surfaceContainerHighest.withAlpha(255),
      child: Padding(
        padding: const EdgeInsets.all(8),
        child: Column(
          children: [
            _digitRow(cs, const ['7', '8', '9']),
            _digitRow(cs, const ['4', '5', '6']),
            _digitRow(cs, const ['1', '2', '3']),
            const SizedBox(height: 6),
            Expanded(
              child: Row(
                children: [
                  Expanded(child: _digitButton(cs, '0')),
                  const SizedBox(width: 6),
                  Expanded(
                    child: _actionButton(
                      color: Colors.red.shade600,
                      icon: Icons.backspace_outlined,
                      iconSize: 24,
                      onTap: onBackspace,
                    ),
                  ),
                  const SizedBox(width: 6),
                  Expanded(
                    child: _actionButton(
                      color: Colors.green.shade600,
                      icon: Icons.check_rounded,
                      iconSize: 30,
                      onTap: onConfirm,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _digitRow(ColorScheme cs, List<String> digits) {
    return Expanded(
      child: Padding(
        padding: const EdgeInsets.only(bottom: 6),
        child: Row(
          children: [
            for (var i = 0; i < digits.length; i++) ...[
              if (i > 0) const SizedBox(width: 6),
              Expanded(child: _digitButton(cs, digits[i])),
            ],
          ],
        ),
      ),
    );
  }

  Widget _digitButton(ColorScheme cs, String digit) {
    return Material(
      color: cs.surface,
      borderRadius: BorderRadius.circular(12),
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: () {
          HapticFeedback.selectionClick();
          onDigit(digit);
        },
        child: Center(
          child: Text(
            digit,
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

  /// 底部动作格（退格 / 对号）：与数字格同尺寸，纯色底 + 白色图标。
  Widget _actionButton({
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
          HapticFeedback.selectionClick();
          onTap();
        },
        child: Center(
          child: Icon(icon, color: Colors.white, size: iconSize),
        ),
      ),
    );
  }
}
