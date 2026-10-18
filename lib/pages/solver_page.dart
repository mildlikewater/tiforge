import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../models/billet_solver.dart';
import '../models/forging_provider.dart';
import '../models/sequence.dart';
import '../theme/app_constants.dart';
import '../widgets/drag_number_field.dart';
import '../widgets/settings_widgets.dart';
import '../widgets/shape_picker.dart';

/// 反算页：由成品尺寸反推所需毛坯重量与尺寸。
///
/// 与计算页的毛坯/序列无关，只做一次性换算，不写回任何状态。
class SolverPage extends StatefulWidget {
  const SolverPage({super.key});

  @override
  State<SolverPage> createState() => _SolverPageState();
}

class _SolverPageState extends State<SolverPage> {
  static const Map<StepShape, List<double>> _defaults = {
    StepShape.square: [500, 500],
    StepShape.round: [500, 500],
    StepShape.plate: [1000, 600, 300],
    StepShape.ring: [500, 800, 300],
    StepShape.stepped: [400, 300, 300, 500],
  };

  StepShape _shape = StepShape.plate;
  late List<double> _values = List.of(_defaults[_shape]!);
  double _lossPercent = 0;
  bool _billetIsSquare = true;

  /// 毛坯两尺寸中哪个是用户最后编辑的（另一个由体积反推）。
  bool _sideActive = false;
  double _billetSide = 424;
  double _billetLength = 1000;

  void _selectShape(StepShape shape) {
    if (shape == _shape) return;
    setState(() {
      _shape = shape;
      _values = List.of(_defaults[shape] ?? const []);
    });
  }

  void _setValue(int index, double v) {
    if (index < 0 || index >= _values.length) return;
    setState(() => _values[index] = v);
  }

  BilletSolution? _solve(ForgingProvider p) {
    return BilletSolver.solve(
      target: StepSnapshot(
        shape: _shape,
        values: _values,
        modOrder: [for (var i = 0; i < _values.length; i++) i],
      ),
      density: p.density,
      lossPercent: _lossPercent,
      billetIsSquare: _billetIsSquare,
      fixedLength: !_sideActive,
      fixedValue: _sideActive ? _billetSide : _billetLength,
    );
  }

  @override
  Widget build(BuildContext context) {
    final p = context.watch<ForgingProvider>();
    final cs = Theme.of(context).colorScheme;
    final solution = _solve(p);

    return Scaffold(
      appBar: AppBar(title: const Text('反算毛坯'), centerTitle: false),
      body: SafeArea(
        bottom: false,
        child: ListView(
          padding: EdgeInsets.fromLTRB(
            kSpace16,
            kSpace8,
            kSpace16,
            MediaQuery.viewPaddingOf(context).bottom + kFloatingNavClearance,
          ),
          children: [
            Text(
              '独立换算：由成品尺寸反推所需毛坯，不会修改计算页的参数与序列。',
              style: TextStyle(fontSize: 11, color: cs.onSurfaceVariant),
            ),
            const SizedBox(height: kSpace16),

            _sectionHeader('成品形状', cs),
            _shapeSelector(cs),
            const SizedBox(height: kSpace16),

            _sectionHeader('成品尺寸 (mm)', cs),
            _dimensionRow(p),
            const SizedBox(height: kSpace16),

            _sectionHeader('工艺损耗 (%)', cs),
            Align(
              alignment: Alignment.centerLeft,
              child: SizedBox(
                width: 140,
                child: DragNumberField(
                  label: '损耗',
                  value: _lossPercent,
                  min: 0,
                  max: 50,
                  unit: '',
                  step: 1,
                  decimals: 1,
                  onChanged: (v) {
                    setState(() => _lossPercent = v);
                    return true;
                  },
                ),
              ),
            ),

            const Divider(height: kSpace32),

            _sectionHeader('毛坯条件', cs),
            SegmentedToggle<ShapeType>(
              value: _billetIsSquare ? ShapeType.square : ShapeType.round,
              options: const [ShapeType.square, ShapeType.round],
              labelFormatter: (t) =>
                  t == ShapeType.square ? '方坯' : '圆坯',
              onChanged: (t) => setState(
                () => _billetIsSquare = t == ShapeType.square,
              ),
            ),
            const SizedBox(height: kSpace8),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: DragNumberField(
                    label: _billetIsSquare ? '边长' : '直径',
                    value: solution?.sideOrDiameter ?? _billetSide,
                    min: kMinInputValue,
                    max: kMaxInputValue,
                    unit: 'mm',
                    step: p.sliderStep.toDouble(),
                    decimals: p.displayDecimals,
                    onChanged: (v) {
                      setState(() {
                        _sideActive = true;
                        _billetSide = v;
                      });
                      return true;
                    },
                  ),
                ),
                const SizedBox(width: kSpace8),
                Expanded(
                  child: DragNumberField(
                    label: '长度',
                    value: solution?.length ?? _billetLength,
                    min: kMinInputValue,
                    max: kMaxInputValue,
                    unit: 'mm',
                    step: p.sliderStep.toDouble(),
                    decimals: p.displayDecimals,
                    onChanged: (v) {
                      setState(() {
                        _sideActive = false;
                        _billetLength = v;
                      });
                      return true;
                    },
                  ),
                ),
              ],
            ),

            const Divider(height: kSpace32),

            _sectionHeader('反算结果', cs),
            _result(cs, p, solution),
          ],
        ),
      ),
    );
  }

  Widget _sectionHeader(String title, ColorScheme cs) {
    return Padding(
      padding: const EdgeInsets.only(bottom: kSpace8),
      child: Text(
        title,
        style: TextStyle(
          fontSize: 15,
          fontWeight: FontWeight.w700,
          color: cs.primary,
        ),
      ),
    );
  }

  Widget _shapeSelector(ColorScheme cs) {
    return Row(
      children: [
        for (var i = 0; i < kStepShapeOptions.length; i++) ...[
          if (i > 0) const SizedBox(width: kSpace6),
          Expanded(child: _shapeTile(cs, kStepShapeOptions[i])),
        ],
      ],
    );
  }

  Widget _shapeTile(ColorScheme cs, StepShape shape) {
    final selected = shape == _shape;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () => _selectShape(shape),
      child: Container(
        height: 56,
        decoration: BoxDecoration(
          color: selected
              ? cs.primary.withAlpha(28)
              : cs.surfaceContainerHighest.withAlpha(90),
          borderRadius: BorderRadius.circular(kRadius12),
          border: Border.all(
            color: selected
                ? cs.primary
                : cs.outlineVariant.withAlpha(110),
            width: selected ? 1.6 : 1,
          ),
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            StepShapeIcon(
              shape,
              size: 22,
              color: selected ? cs.primary : cs.onSurfaceVariant,
            ),
            const SizedBox(height: kSpace2),
            Text(
              shape.label,
              style: TextStyle(
                fontSize: 10,
                fontWeight: selected ? FontWeight.w600 : FontWeight.w400,
                color: selected ? cs.primary : cs.onSurfaceVariant,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _dimensionRow(ForgingProvider p) {
    final labels = _shape.fieldLabels;
    final compact = labels.length > 3;
    return Row(
      children: [
        for (var i = 0; i < labels.length; i++) ...[
          if (i > 0) const SizedBox(width: kSpace6),
          Expanded(
            child: DragNumberField(
              label: labels[i],
              value: i < _values.length ? _values[i] : 0,
              min: _shape == StepShape.ring && i == 0
                  ? 0
                  : kMinInputValue,
              max: kMaxInputValue,
              unit: 'mm',
              step: p.sliderStep.toDouble(),
              compact: compact,
              decimals: p.displayDecimals,
              onChanged: (v) {
                _setValue(i, v);
                return true;
              },
            ),
          ),
        ],
      ],
    );
  }

  Widget _result(
    ColorScheme cs,
    ForgingProvider p,
    BilletSolution? solution,
  ) {
    if (solution == null) {
      return Container(
        padding: const EdgeInsets.all(kSpace12),
        decoration: surfaceBoxDecoration(cs, radius: kRadius14),
        child: Text(
          '请填写有效的成品尺寸与毛坯条件',
          style: TextStyle(fontSize: 12, color: cs.onSurfaceVariant),
        ),
      );
    }
    final shapeLabel = solution.isSquare ? '方坯' : '圆坯';
    final sideLabel = solution.isSquare ? '边长' : '直径';
    return Container(
      padding: const EdgeInsets.all(kSpace12),
      decoration: surfaceBoxDecoration(cs, radius: kRadius14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            '所需毛坯重量',
            style: TextStyle(fontSize: 11, color: cs.onSurfaceVariant),
          ),
          Text(
            p.formatDisplayWeight(solution.weightKg),
            style: TextStyle(
              fontSize: 24,
              fontWeight: FontWeight.w700,
              color: cs.primary,
            ),
          ),
          const SizedBox(height: kSpace6),
          Text(
            '推荐毛坯：$shapeLabel $sideLabel '
            '${formatDimension(solution.sideOrDiameter, p.displayPrecision)}'
            ' × 长度 ${formatDimension(solution.length, p.displayPrecision)} mm',
            style: TextStyle(fontSize: 12, color: cs.onSurface),
          ),
          const SizedBox(height: kSpace2),
          Text(
            '毛坯体积 ${formatWeightText(solution.billetVolume)} mm³ · '
            '成品净重 ${p.formatDisplayWeight(solution.targetVolume * p.density * 1e-6)}',
            style: TextStyle(fontSize: 10.5, color: cs.outline),
          ),
          const SizedBox(height: kSpace2),
          Text(
            '按当前牌号 ${p.alloyGradeName}（${p.density.toStringAsFixed(2)} g/cm³）'
            '与损耗 ${_lossPercent.toStringAsFixed(1)}% 计算',
            style: TextStyle(fontSize: 10.5, color: cs.outline),
          ),
        ],
      ),
    );
  }
}
