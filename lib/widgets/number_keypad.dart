import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

/// 本软件自带数字小键盘：3 列 4 排，仅包含 0-9 和绿色的对号。
/// 按计算器习惯排列（数字从下往上增大），对号位于右下角占 2 列 1 排。
class NumberKeypad extends StatelessWidget {
  final ValueChanged<String> onDigit;
  final VoidCallback onConfirm;

  const NumberKeypad({
    super.key,
    required this.onDigit,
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
                    flex: 2,
                    child: Material(
                      color: Colors.green.shade600,
                      borderRadius: BorderRadius.circular(12),
                      child: InkWell(
                        borderRadius: BorderRadius.circular(12),
                        onTap: () {
                          HapticFeedback.selectionClick();
                          onConfirm();
                        },
                        child: const Center(
                          child: Icon(
                            Icons.check_rounded,
                            color: Colors.white,
                            size: 30,
                          ),
                        ),
                      ),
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
}
