import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

/// 独立的数字输入框组件：自己维护 Controller 和 FocusNode，
/// 值被外部修改时只在失焦状态下同步，避免输入时焦点/光标跳动。
class NumberInputWidget extends StatefulWidget {
  final String label;
  final double value;
  final String unit;
  final int decimals;
  final ColorScheme cs;
  final bool Function(double) isValid;
  final ValueChanged<double> onChanged;

  const NumberInputWidget({
    super.key,
    required this.label,
    required this.value,
    required this.unit,
    required this.decimals,
    required this.cs,
    required this.isValid,
    required this.onChanged,
  });

  @override
  State<NumberInputWidget> createState() => _NumberInputWidgetState();
}

class _NumberInputWidgetState extends State<NumberInputWidget> {
  late final TextEditingController _ctrl;
  late final FocusNode _focusNode;
  bool _error = false;

  @override
  void initState() {
    super.initState();
    _ctrl = TextEditingController(
      text: widget.value.toStringAsFixed(widget.decimals),
    );
    _focusNode = FocusNode();
    _focusNode.addListener(_syncTextOnFocusLost);
  }

  void _syncTextOnFocusLost() {
    if (!_focusNode.hasFocus) {
      _error = false;
      _ctrl.text = widget.value.toStringAsFixed(widget.decimals);
    }
  }

  @override
  void didUpdateWidget(covariant NumberInputWidget oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.value != oldWidget.value && !_focusNode.hasFocus) {
      _error = false;
      _ctrl.text = widget.value.toStringAsFixed(widget.decimals);
    }
  }

  @override
  void dispose() {
    _focusNode.removeListener(_syncTextOnFocusLost);
    _ctrl.dispose();
    _focusNode.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          widget.label,
          style: TextStyle(fontSize: 12, color: widget.cs.onSurfaceVariant),
        ),
        const SizedBox(height: 4),
        TextField(
          controller: _ctrl,
          focusNode: _focusNode,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          style: TextStyle(
            color: _error ? Colors.orange : widget.cs.onSurface,
          ),
          decoration: InputDecoration(
            isDense: true,
            suffixText: widget.unit.isNotEmpty ? widget.unit : null,
            border: const OutlineInputBorder(),
            contentPadding: const EdgeInsets.symmetric(
              horizontal: 10,
              vertical: 10,
            ),
          ),
          onChanged: (v) {
            final d = double.tryParse(v);
            if (d == null || d.isNaN || d.isInfinite) {
              setState(() => _error = v.isNotEmpty);
              return;
            }
            if (!widget.isValid(d)) {
              setState(() => _error = true);
              return;
            }
            setState(() => _error = false);
            widget.onChanged(d);
          },
        ),
      ],
    );
  }
}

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
    final n = options.length;
    final selectedIndex = options.indexOf(value).clamp(0, n - 1);

    return Container(
      height: 36,
      decoration: BoxDecoration(
        color: cs.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: cs.outlineVariant.withAlpha(128), width: 1.5),
      ),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final segW = constraints.maxWidth / n;

          return Stack(
            alignment: Alignment.center,
            children: [
              AnimatedAlign(
                duration: const Duration(milliseconds: 400),
                curve: Curves.elasticOut,
                alignment: _alignmentForIndex(selectedIndex, n),
                child: Container(
                  width: segW,
                  height: 36,
                  decoration: BoxDecoration(
                    color: cs.primary,
                    borderRadius: BorderRadius.circular(14),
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
                        HapticFeedback.lightImpact();
                        onChanged(options[i]);
                      },
                      child: SizedBox(
                        height: double.infinity,
                        child: Center(
                          child: AnimatedDefaultTextStyle(
                            duration: const Duration(milliseconds: 250),
                            style: TextStyle(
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
