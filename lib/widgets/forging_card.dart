import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import '../models/forging_provider.dart';

class ForgingCard extends StatefulWidget {
  final int cardIndex;

  const ForgingCard({super.key, required this.cardIndex});

  @override
  State<ForgingCard> createState() => _ForgingCardState();
}

class _ForgingCardState extends State<ForgingCard> {
  final _sideCtrl = TextEditingController();
  final _lenCtrl = TextEditingController();
  final _sideFocus = FocusNode();
  final _lenFocus = FocusNode();
  bool _sideError = false;
  bool _lenError = false;
  bool _syncing = false;
  late final ForgingProvider _provider;

  bool get _isCard1 => widget.cardIndex == 1;

  @override
  void initState() {
    super.initState();
    _provider = context.read<ForgingProvider>();
    _provider.addListener(_onProviderChange);
    _syncFromProvider(_provider);
    _sideFocus.addListener(_syncAfterFocusChange);
    _lenFocus.addListener(_syncAfterFocusChange);
  }

  @override
  void dispose() {
    _provider.removeListener(_onProviderChange);
    _sideCtrl.dispose();
    _lenCtrl.dispose();
    _sideFocus.dispose();
    _lenFocus.dispose();
    super.dispose();
  }

  void _onProviderChange() {
    if (!mounted) return;
    _syncFromProvider(_provider);
    setState(() {});
  }

  void _syncAfterFocusChange() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _syncFromProvider(_provider);
      setState(() {});
    });
  }

  void _syncFromProvider(ForgingProvider p) {
    _syncing = true;
    if (!_sideFocus.hasFocus) {
      _sideError = false;
      final v = _isCard1 ? p.displayCard1SideOrDiameter() : p.displayCard2SideOrDiameter();
      _sideCtrl.text = v > 0 ? v.toStringAsFixed(0) : '';
    }
    if (!_lenFocus.hasFocus) {
      _lenError = false;
      final v = _isCard1 ? p.displayCard1Length() : p.displayCard2Length();
      _lenCtrl.text = v > 0 ? v.toStringAsFixed(0) : '';
    }
    _syncing = false;
  }

  void _onSideChanged(String text, double min, double max, ForgingProvider p) {
    if (_syncing) return;
    final v = double.tryParse(text);
    if (v == null || v < min || v > max) {
      setState(() => _sideError = text.isNotEmpty);
      return;
    }
    setState(() => _sideError = false);
    if (_isCard1) {
      p.setCard1SideOrDiameter(v);
    } else {
      p.setCard2SideOrDiameter(v);
    }
  }

  void _onLengthChanged(String text, double min, double max, ForgingProvider p) {
    if (_syncing) return;
    final v = double.tryParse(text);
    if (v == null || v < min || v > max) {
      setState(() => _lenError = text.isNotEmpty);
      return;
    }
    setState(() => _lenError = false);
    if (_isCard1) {
      p.setCard1Length(v);
    } else {
      p.setCard2Length(v);
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = context.watch<ForgingProvider>();
    final cs = Theme.of(context).colorScheme;

    final k = _isCard1 ? p.card1K : p.card2K;
    final isUpsetting = _isCard1 ? p.card1IsUpsetting : p.card2IsUpsetting;
    final oldArea = _isCard1 ? p.baseArea : p.card1Area;
    final cardIsSquare = _isCard1 ? p.card1IsSquare : p.card2IsSquare;

    final lengthMin = _isCard1 ? p.card1LengthMin : p.card2LengthMin;
    final lengthMax = _isCard1 ? p.card1LengthMax : p.card2LengthMax;
    final step = p.sliderStep.toDouble();

    final kOk = k >= p.kWarningLow && k <= p.kWarningHigh;
    final showWarning = oldArea > 0 && !kOk;

    final title = isUpsetting ? '镦粗' : '拔长';

    final sideOrDiam = _isCard1 ? p.card1SideOrDiameter : p.card2SideOrDiameter;
    final len = _isCard1 ? p.card1Length : p.card2Length;
    final sideMin = _isCard1 ? p.card1SideMin : p.card2SideMin;
    final sideMax = _isCard1 ? p.card1SideMax : p.card2SideMax;
    final sideLabel = cardIsSquare ? '边长' : '直径';

    final sideSliderValid = sideMin < sideMax && sideMin > 0;
    final lenSliderValid = lengthMin < lengthMax && lengthMin > 0;
    final enabled = p.hasBaseValues;

    return Container(
      margin: const EdgeInsets.symmetric(vertical: 6),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: cs.surface,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: cs.outlineVariant.withAlpha(100), width: 1.5),
        boxShadow: [
          BoxShadow(
            color: cs.shadow.withAlpha(20),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Title row
          Row(
            children: [
              Text(title,
                  style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700, color: cs.onSurface)),
              const Spacer(),
              Text(
                'K=${k.toStringAsFixed(2)}',
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                  color: showWarning ? cs.error : cs.onSurfaceVariant,
                ),
              ),
              if (showWarning) ...[
                const SizedBox(width: 4),
                Icon(Icons.warning_amber_rounded, size: 18, color: cs.error),
              ],
              const SizedBox(width: 10),
              _MiniShapeToggle(
                isSquare: cardIsSquare,
                cs: cs,
                onToggle: () {
                  HapticFeedback.lightImpact();
                  if (_isCard1) {
                    p.setCard1ShapeType(cardIsSquare ? ShapeType.round : ShapeType.square);
                  } else {
                    p.setCard2ShapeType(cardIsSquare ? ShapeType.round : ShapeType.square);
                  }
                },
              ),
            ],
          ),
          const SizedBox(height: 12),

          // Side/diameter row
          _buildEditableSliderRow(
            label: sideLabel,
            controller: _sideCtrl,
            focus: _sideFocus,
            hasError: _sideError,
            sliderValue: sideOrDiam,
            min: sideMin,
            max: sideMax,
            step: step,
            cs: cs,
            enabled: enabled && sideSliderValid,
            onTextChanged: (v) => _onSideChanged(v, sideMin, sideMax, p),
            onSliderChanged: (v) {
              HapticFeedback.selectionClick();
              setState(() => _sideError = false);
              if (_isCard1) {
                p.setCard1SideOrDiameter(v);
              } else {
                p.setCard2SideOrDiameter(v);
              }
            },
          ),
          const SizedBox(height: 6),

          // Length row
          _buildEditableSliderRow(
            label: '长度',
            controller: _lenCtrl,
            focus: _lenFocus,
            hasError: _lenError,
            sliderValue: len,
            min: lengthMin,
            max: lengthMax,
            step: step,
            cs: cs,
            enabled: enabled && lenSliderValid,
            onTextChanged: (v) => _onLengthChanged(v, lengthMin, lengthMax, p),
            onSliderChanged: (v) {
              HapticFeedback.selectionClick();
              setState(() => _lenError = false);
              if (_isCard1) {
                p.setCard1Length(v);
              } else {
                p.setCard2Length(v);
              }
            },
          ),
        ],
      ),
    );
  }

  Widget _buildEditableSliderRow({
    required String label,
    required TextEditingController controller,
    required FocusNode focus,
    required bool hasError,
    required double sliderValue,
    required double min,
    required double max,
    required double step,
    required ColorScheme cs,
    required bool enabled,
    required ValueChanged<String> onTextChanged,
    required ValueChanged<double> onSliderChanged,
  }) {
    // When the operation is impossible within the configured limits the
    // effective bounds can be inverted (min > max). Degenerate the slider
    // to a single position instead of passing an invalid range to Slider.
    final rangeValid = min.isFinite && max.isFinite && min <= max;
    final safeMin =
        (rangeValid ? min : (sliderValue.isFinite ? sliderValue : 0)).toDouble();
    final safeMax = (rangeValid ? max : safeMin).toDouble();
    final rawValue = sliderValue.isNaN || sliderValue.isInfinite ? safeMin : sliderValue;
    final safeValue = rawValue.clamp(safeMin, safeMax).toDouble();
    final range = safeMax - safeMin;
    final divisions = range > 0 ? (range / step).round().clamp(1, 500) : 1;

    return Row(
      children: [
        SizedBox(
          width: 32,
          child: Text(label, style: TextStyle(fontSize: 13, color: cs.onSurfaceVariant)),
        ),
        const SizedBox(width: 2),
        SizedBox(
          width: 66,
          child: TextField(
            controller: controller,
            focusNode: focus,
            enabled: enabled,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w600,
              color: hasError ? Colors.orange : cs.onSurface,
            ),
            decoration: InputDecoration(
              isDense: true,
              contentPadding: const EdgeInsets.symmetric(horizontal: 6, vertical: 8),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(8),
                borderSide: BorderSide(color: cs.outlineVariant.withAlpha(120)),
              ),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(8),
                borderSide: BorderSide(color: cs.outlineVariant.withAlpha(120)),
              ),
              focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(8),
                borderSide: BorderSide(color: hasError ? Colors.orange : cs.primary, width: 2),
              ),
            ),
            onChanged: onTextChanged,
          ),
        ),
        Expanded(
          child: Slider(
            value: safeValue,
            min: safeMin,
            max: safeMax,
            divisions: enabled ? divisions : null,
            activeColor: cs.primary,
            onChanged: enabled ? onSliderChanged : null,
          ),
        ),
      ],
    );
  }
}

class _MiniShapeToggle extends StatelessWidget {
  final bool isSquare;
  final ColorScheme cs;
  final VoidCallback onToggle;

  const _MiniShapeToggle({
    required this.isSquare,
    required this.cs,
    required this.onToggle,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onToggle,
      child: Container(
        width: 56,
        height: 28,
        decoration: BoxDecoration(
          color: cs.surfaceContainerHighest,
          borderRadius: BorderRadius.circular(14),
        ),
        child: LayoutBuilder(
          builder: (context, constraints) {
            final halfW = 28.0;
            final capsuleW = 24.0;
            final capsuleH = 24.0;

            return Stack(
              alignment: Alignment.center,
              children: [
                AnimatedAlign(
                  duration: const Duration(milliseconds: 300),
                  curve: Curves.elasticOut,
                  alignment: isSquare ? Alignment.centerLeft : Alignment.centerRight,
                  child: SizedBox(
                    width: halfW,
                    height: 28,
                    child: Center(
                      child: Container(
                        width: capsuleW,
                        height: capsuleH,
                        decoration: BoxDecoration(
                          color: cs.primary,
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                    ),
                  ),
                ),
                Row(
                  children: [
                    SizedBox(
                      width: halfW,
                      child: Center(
                        child: Icon(Icons.square_outlined, size: 14,
                            color: isSquare ? cs.onPrimary : cs.onSurfaceVariant),
                      ),
                    ),
                    SizedBox(
                      width: halfW,
                      child: Center(
                        child: Icon(Icons.circle_outlined, size: 14,
                            color: !isSquare ? cs.onPrimary : cs.onSurfaceVariant),
                      ),
                    ),
                  ],
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}
