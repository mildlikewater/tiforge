import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import '../models/forging_provider.dart';

class MatrixPanel extends StatefulWidget {
  const MatrixPanel({super.key});

  @override
  State<MatrixPanel> createState() => _MatrixPanelState();
}

class _MatrixPanelState extends State<MatrixPanel> {
  final _weightCtrl = TextEditingController();
  final _sideCtrl = TextEditingController();
  final _lengthCtrl = TextEditingController();

  final _weightFocus = FocusNode();
  final _sideFocus = FocusNode();
  final _lengthFocus = FocusNode();

  bool _syncing = false;
  late final ForgingProvider _provider;

  @override
  void initState() {
    super.initState();
    _provider = context.read<ForgingProvider>();
    _provider.addListener(_onProviderChange);
    _syncControllers(_provider);

    _weightFocus.addListener(_syncAfterFocusChange);
    _sideFocus.addListener(_syncAfterFocusChange);
    _lengthFocus.addListener(_syncAfterFocusChange);
  }

  @override
  void dispose() {
    _provider.removeListener(_onProviderChange);

    _weightCtrl.dispose();
    _sideCtrl.dispose();
    _lengthCtrl.dispose();
    _weightFocus.dispose();
    _sideFocus.dispose();
    _lengthFocus.dispose();
    super.dispose();
  }

  void _onProviderChange() {
    if (!mounted) return;
    _syncControllers(_provider);
    setState(() {});
  }

  void _syncAfterFocusChange() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _syncControllers(_provider);
    });
  }

  void _syncControllers(ForgingProvider p) {
    _syncing = true;
    if (!_weightFocus.hasFocus) {
      final w = p.displayWeightForUnit();
      _weightCtrl.text = w > 0 ? formatWeightText(w) : '';
    }
    if (!_sideFocus.hasFocus) {
      final v = p.displaySideOrDiameter();
      _sideCtrl.text = v > 0 ? v.toStringAsFixed(0) : '';
    }
    if (!_lengthFocus.hasFocus) {
      final v = p.displayLength();
      _lengthCtrl.text = v > 0 ? v.toStringAsFixed(0) : '';
    }
    _syncing = false;
  }

  @override
  Widget build(BuildContext context) {
    final p = context.watch<ForgingProvider>();
    final cs = Theme.of(context).colorScheme;

    return Container(
      decoration: BoxDecoration(
        color: cs.surfaceContainerHighest.withAlpha(64),
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: cs.outlineVariant.withAlpha(128), width: 1.5),
      ),
      padding: const EdgeInsets.all(12),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              Expanded(child: _buildShapeToggle(p, cs)),
              const SizedBox(width: 10),
              Expanded(
                child: _buildParamCell(
                  p,
                  ParamType.side,
                  p.isSquare ? '边长' : '直径',
                  'mm',
                  _sideCtrl,
                  _sideFocus,
                  cs,
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: _buildParamCell(
                  p,
                  ParamType.weight,
                  '重量',
                  p.weightUnitLabel,
                  _weightCtrl,
                  _weightFocus,
                  cs,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _buildParamCell(
                  p,
                  ParamType.length,
                  '长度',
                  'mm',
                  _lengthCtrl,
                  _lengthFocus,
                  cs,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildShapeToggle(ForgingProvider p, ColorScheme cs) {
    final isSq = p.isSquare;

    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () {
        HapticFeedback.lightImpact();
        FocusManager.instance.primaryFocus?.unfocus();
        p.setShapeType(isSq ? ShapeType.round : ShapeType.square);
      },
      child: Container(
        height: 72,
        decoration: BoxDecoration(
          color: cs.surfaceContainerHighest,
          borderRadius: BorderRadius.circular(14),
        ),
        child: LayoutBuilder(
          builder: (context, constraints) {
            final halfW = constraints.maxWidth / 2;

            return Stack(
              alignment: Alignment.center,
              children: [
                AnimatedAlign(
                  duration: const Duration(milliseconds: 400),
                  curve: Curves.elasticOut,
                  alignment: isSq
                      ? Alignment.centerLeft
                      : Alignment.centerRight,
                  child: Container(
                    width: halfW,
                    height: 72,
                    decoration: BoxDecoration(
                      color: cs.primary,
                      borderRadius: BorderRadius.circular(14),
                    ),
                  ),
                ),
                Row(
                  children: [
                    SizedBox(
                      width: halfW,
                      child: Center(
                        child: Icon(
                          Icons.square_outlined,
                          size: 28,
                          color: isSq ? cs.onPrimary : cs.onSurfaceVariant,
                        ),
                      ),
                    ),
                    SizedBox(
                      width: halfW,
                      child: Center(
                        child: Icon(
                          Icons.circle_outlined,
                          size: 28,
                          color: !isSq ? cs.onPrimary : cs.onSurfaceVariant,
                        ),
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

  Widget _buildParamCell(
    ForgingProvider p,
    ParamType type,
    String label,
    String unit,
    TextEditingController ctrl,
    FocusNode focus,
    ColorScheme cs,
  ) {
    final active = p.isParamActive(type);
    final bgColor = active ? cs.surface : cs.primaryContainer;

    return Container(
      height: 72,
      decoration: BoxDecoration(
        color: bgColor,
        borderRadius: BorderRadius.circular(14),
      ),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      child: Stack(
        children: [
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              if (type == ParamType.weight)
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      label,
                      style: TextStyle(
                        fontSize: 11,
                        color: cs.onSurfaceVariant,
                      ),
                    ),
                    const SizedBox(width: 3),
                    GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onLongPress: () {
                        HapticFeedback.mediumImpact();
                        FocusManager.instance.primaryFocus?.unfocus();
                        p.toggleWeightUnit();
                      },
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 4,
                          vertical: 1,
                        ),
                        decoration: BoxDecoration(
                          color: cs.primaryContainer.withAlpha(160),
                          borderRadius: BorderRadius.circular(4),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              unit,
                              style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w600,
                                color: cs.onPrimaryContainer,
                              ),
                            ),
                            const SizedBox(width: 2),
                            Icon(
                              Icons.swap_vert,
                              size: 10,
                              color: cs.onPrimaryContainer,
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                )
              else
                Text(
                  '$label $unit',
                  style: TextStyle(fontSize: 11, color: cs.onSurfaceVariant),
                ),
              const SizedBox(height: 1),
              TextField(
                controller: ctrl,
                focusNode: focus,
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                ),
                style: TextStyle(
                  fontSize: 22,
                  fontWeight: FontWeight.w600,
                  color: cs.onSurface,
                ),
                decoration: const InputDecoration(
                  isDense: true,
                  contentPadding: EdgeInsets.zero,
                  border: InputBorder.none,
                ),
                onChanged: (v) {
                  if (_syncing) return;
                  final val = double.tryParse(v);
                  if (val == null || val.isNaN || val.isInfinite) return;
                  switch (type) {
                    case ParamType.weight:
                      p.setWeight(p.weightInputToKg(val));
                      break;
                    case ParamType.side:
                      p.setSideOrDiameter(val);
                      break;
                    case ParamType.length:
                      p.setLength(val);
                      break;
                  }
                },
              ),
            ],
          ),
          if (active)
            Positioned(
              right: 2,
              top: 4,
              child: Container(
                width: 7,
                height: 7,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: cs.primary,
                ),
              ),
            ),
        ],
      ),
    );
  }
}
