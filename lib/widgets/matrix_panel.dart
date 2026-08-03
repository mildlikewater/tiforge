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
      _weightCtrl.text = w > 0 ? w.round().toString() : '';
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
        border: Border.all(
          color: cs.outlineVariant.withAlpha(128),
          width: 1.5,
        ),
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
                  p, ParamType.side,
                  p.isSquare ? '边长' : '直径', 'mm',
                  _sideCtrl, _sideFocus, cs,
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: _buildParamCell(
                  p, ParamType.weight, '重量', p.weightUnitLabel,
                  _weightCtrl, _weightFocus, cs,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _buildParamCell(
                  p, ParamType.length, '长度', 'mm',
                  _lengthCtrl, _lengthFocus, cs,
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          _buildGradeSelector(p, cs),
        ],
      ),
    );
  }

  Widget _buildGradeSelector(ForgingProvider p, ColorScheme cs) {
    return Container(
      height: 40,
      padding: const EdgeInsets.symmetric(horizontal: 10),
      decoration: BoxDecoration(
        color: cs.surface,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: cs.outlineVariant.withAlpha(128), width: 1.2),
      ),
      child: Row(
        children: [
          Icon(Icons.science_outlined, size: 16, color: cs.primary),
          const SizedBox(width: 6),
          Text(
            '牌号',
            style: TextStyle(fontSize: 12, color: cs.onSurfaceVariant),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: DropdownButton<String>(
              value: p.isCustomGrade ? null : p.alloyGradeName,
              hint: const Text(
                '自定义',
                style: TextStyle(fontSize: 13),
                overflow: TextOverflow.ellipsis,
              ),
              isDense: true,
              isExpanded: true,
              underline: const SizedBox.shrink(),
              borderRadius: BorderRadius.circular(12),
              items: [
                for (final g in p.alloyGrades)
                  DropdownMenuItem(
                    value: g.name,
                    child: Text(
                      g.name,
                      style: const TextStyle(fontSize: 13),
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
              ],
              onChanged: (name) {
                if (name == null) return;
                for (final g in p.alloyGrades) {
                  if (g.name == name) {
                    HapticFeedback.selectionClick();
                    p.setAlloyGrade(g);
                    break;
                  }
                }
              },
            ),
          ),
          const SizedBox(width: 4),
          Text(
            '${p.density.toStringAsFixed(2)} g/cm³',
            style: TextStyle(fontSize: 11, color: cs.onSurfaceVariant),
          ),
        ],
      ),
    );
  }

  Widget _buildShapeToggle(ForgingProvider p, ColorScheme cs) {
    final isSq = p.isSquare;

    return Container(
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
                alignment: isSq ? Alignment.centerLeft : Alignment.centerRight,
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
                  _shapeHalf(
                    halfW: halfW,
                    cs: cs,
                    selected: isSq,
                    icon: Icons.square_outlined,
                    onTap: () {
                      HapticFeedback.lightImpact();
                      p.setShapeType(ShapeType.square);
                    },
                  ),
                  _shapeHalf(
                    halfW: halfW,
                    cs: cs,
                    selected: !isSq,
                    icon: Icons.circle_outlined,
                    onTap: () {
                      HapticFeedback.lightImpact();
                      p.setShapeType(ShapeType.round);
                    },
                  ),
                ],
              ),
            ],
          );
        },
      ),
    );
  }

  Widget _shapeHalf({
    required double halfW,
    required ColorScheme cs,
    required bool selected,
    required IconData icon,
    required VoidCallback onTap,
  }) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: SizedBox(
        width: halfW,
        height: double.infinity,
        child: Center(
          child: Icon(
            icon,
            size: 28,
            color: selected ? cs.onPrimary : cs.onSurfaceVariant,
          ),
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
                    Text(label,
                        style: TextStyle(
                            fontSize: 11, color: cs.onSurfaceVariant)),
                    const SizedBox(width: 3),
                    GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onLongPress: () {
                        HapticFeedback.mediumImpact();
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
                Text('$label $unit',
                    style:
                        TextStyle(fontSize: 11, color: cs.onSurfaceVariant)),
              const SizedBox(height: 1),
              TextField(
                controller: ctrl,
                focusNode: focus,
                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                style: TextStyle(fontSize: 22, fontWeight: FontWeight.w600, color: cs.onSurface),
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
                decoration: BoxDecoration(shape: BoxShape.circle, color: cs.primary),
              ),
            ),
        ],
      ),
    );
  }
}
