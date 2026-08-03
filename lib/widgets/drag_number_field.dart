import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

/// 长按数字框约 0.7s 后不松手上下滑动即可调节数值。
///
/// - 长按识别前手指移动超过触摸容差会放弃（让位给页面滚动）；
/// - 长按生效后前 24px 为“安全区”，手指遮挡不影响微调；
/// - 超过安全区后非线性加速：离起点越远，数值变化越快；
/// - 数值每跳动一次触发一次震动反馈。
class DragNumberField extends StatefulWidget {
  final String label;
  final double value;
  final double min;
  final double max;
  final String unit;
  final double step;
  final ValueChanged<double> onChanged;
  final bool enabled;

  const DragNumberField({
    super.key,
    required this.label,
    required this.value,
    required this.min,
    required this.max,
    required this.unit,
    required this.step,
    required this.onChanged,
    this.enabled = true,
  });

  @override
  State<DragNumberField> createState() => _DragNumberFieldState();
}

class _DragNumberFieldState extends State<DragNumberField> {
  static const double _safeZone = 24;

  bool _armed = false;
  double _startDy = 0;
  double _startValue = 0;
  double _lastSent = 0;

  bool get _usable =>
      widget.enabled &&
      widget.min.isFinite &&
      widget.max.isFinite &&
      widget.min <= widget.max;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final display = widget.value.isFinite ? widget.value.toStringAsFixed(0) : '--';

    return Opacity(
      opacity: _usable ? 1 : 0.45,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: _usable ? _editViaDialog : null,
        child: RawGestureDetector(
          gestures: {
            LongPressGestureRecognizer:
                GestureRecognizerFactoryWithHandlers<LongPressGestureRecognizer>(
              () => LongPressGestureRecognizer(
                duration: const Duration(milliseconds: 700),
              ),
              (recognizer) {
                recognizer
                  ..onLongPressStart = _usable ? _onStart : null
                  ..onLongPressMoveUpdate = _usable ? _onMove : null
                  ..onLongPressEnd = _onEnd
                  ..onLongPressCancel = _onCancel;
              },
            ),
          },
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 150),
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
            decoration: BoxDecoration(
              color: cs.surfaceContainerHighest
                  .withAlpha(_armed ? 220 : 120),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(
                color: _armed ? cs.primary : cs.outlineVariant.withAlpha(140),
                width: _armed ? 2 : 1.2,
              ),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  widget.label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontSize: 10, color: cs.onSurfaceVariant),
                ),
                const SizedBox(height: 2),
                FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    display,
                    style: TextStyle(
                      fontSize: 19,
                      fontWeight: FontWeight.w700,
                      color: _armed ? cs.primary : cs.onSurface,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _editViaDialog() async {
    final ctrl = TextEditingController(
      text: widget.value.isFinite ? widget.value.toStringAsFixed(0) : '',
    );
    final input = await showDialog<double>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text('输入${widget.label}'),
        content: TextField(
          controller: ctrl,
          autofocus: true,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          decoration: InputDecoration(
            suffixText: widget.unit.isNotEmpty ? widget.unit : null,
            border: const OutlineInputBorder(),
          ),
          onSubmitted: (v) => Navigator.of(dialogContext).pop(
            double.tryParse(v),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(),
            child: const Text('取消'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop(
              double.tryParse(ctrl.text),
            ),
            child: const Text('确定'),
          ),
        ],
      ),
    );
    if (input == null || input.isNaN || input.isInfinite) return;
    final clamped = input.clamp(widget.min, widget.max);
    if ((clamped - widget.value).abs() < 1e-9) return;
    widget.onChanged(clamped);
  }

  void _onStart(LongPressStartDetails details) {
    HapticFeedback.mediumImpact();
    setState(() {
      _armed = true;
      _startDy = details.globalPosition.dy;
      _startValue = widget.value;
      _lastSent = widget.value;
    });
  }

  void _onMove(LongPressMoveUpdateDetails details) {
    if (!_armed) return;
    final dy = details.globalPosition.dy - _startDy;
    final abs = dy.abs();
    if (abs <= _safeZone) return;

    // 非线性：d = 有效滑动距离，速度随距离增大而加快。
    final eff = abs - _safeZone;
    final raw = (eff / 16) * (1 + eff / 400);
    final ticks = raw.round();
    final delta = (dy < 0 ? 1 : -1) * ticks; // 上滑增大、下滑减小
    final target = (_startValue + delta * widget.step).clamp(
      widget.min,
      widget.max,
    );

    if ((target - _lastSent).abs() >= widget.step - 1e-9) {
      _lastSent = target;
      HapticFeedback.selectionClick();
      widget.onChanged(target);
    }
  }

  void _onEnd(LongPressEndDetails details) {
    if (!_armed) return;
    setState(() => _armed = false);
  }

  void _onCancel() {
    if (!_armed) return;
    setState(() => _armed = false);
  }
}
