import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/billet_solver.dart';
import '../models/forging_provider.dart';
import '../models/sequence.dart';
import '../theme/app_constants.dart';
import '../theme/design_tokens.dart';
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
    final solution = _solve(p);
    // 与毛坯条件的方/圆格子同宽：内容宽度减去一个格子间距后的一半。
    final halfTileWidth =
        (MediaQuery.sizeOf(context).width - 2 * kPagePadding - 6) / 2;

    return Scaffold(
      appBar: AppBar(title: const Text('反算毛坯')),
      body: SafeArea(
        bottom: false,
        child: ListView(
          padding: EdgeInsets.fromLTRB(
            kPagePadding,
            kSpace4,
            kPagePadding,
            MediaQuery.viewPaddingOf(context).bottom + kFloatingNavClearance,
          ),
          children: [
            Text(
              '独立换算：由成品尺寸反推所需毛坯，不会修改计算页的参数与序列。',
              style: AppTextStyles.caption.copyWith(
                color: AppPalette.inkTertiary,
              ),
            ),
            const SizedBox(height: 20),

            _sectionHeader('成品形状'),
            _shapeSelector(),
            const SizedBox(height: 20),

            _sectionHeader('成品尺寸 (mm)'),
            _dimensionRow(p),
            const SizedBox(height: 20),

            _sectionHeader('工艺损耗 (%)'),
            Align(
              alignment: Alignment.centerLeft,
              child: SizedBox(
                width: halfTileWidth,
                child: DragNumberField(
                  label: '损耗',
                  value: _lossPercent,
                  min: 0,
                  max: 50,
                  unit: '%',
                  step: 1,
                  decimals: 1,
                  onChanged: (v) {
                    setState(() => _lossPercent = v);
                    return true;
                  },
                ),
              ),
            ),
            const SizedBox(height: 20),

            _sectionHeader('毛坯条件'),
            SegmentedToggle<ShapeType>(
              value: _billetIsSquare ? ShapeType.square : ShapeType.round,
              options: const [ShapeType.square, ShapeType.round],
              labelFormatter: (t) => t == ShapeType.square ? '方坯' : '圆坯',
              height: kTileHeight,
              onChanged: (t) => setState(
                () => _billetIsSquare = t == ShapeType.square,
              ),
            ),
            const SizedBox(height: 10),
            Row(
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
                const SizedBox(width: kRowGap),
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
            const SizedBox(height: 20),

            _sectionHeader('反算结果'),
            _result(p, solution),
          ],
        ),
      ),
    );
  }

  Widget _sectionHeader(String title) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Text(
        title,
        style: AppTextStyles.sectionTitle.copyWith(
          color: AppPalette.inkTertiary,
        ),
      ),
    );
  }

  Widget _shapeSelector() {
    return Row(
      children: [
        for (var i = 0; i < kStepShapeOptions.length; i++) ...[
          if (i > 0) const SizedBox(width: kSpace6),
          Expanded(child: _shapeTile(kStepShapeOptions[i])),
        ],
      ],
    );
  }

  Widget _shapeTile(StepShape shape) {
    final cs = Theme.of(context).colorScheme;
    final selected = shape == _shape;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () => _selectShape(shape),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 150),
        height: kTileHeight,
        decoration: BoxDecoration(
          color: selected ? appTint(cs.primary) : AppPalette.fill,
          borderRadius: BorderRadius.circular(kRadiusControl),
          border: Border.all(
            color: selected ? cs.primary : AppPalette.hairline,
            width: selected ? 1.2 : 1,
          ),
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            StepShapeIcon(
              shape,
              size: 22,
              color: selected ? cs.primary : AppPalette.inkTertiary,
            ),
            const SizedBox(height: 2),
            Text(
              shape.label,
              style: AppTextStyles.label.copyWith(
                fontWeight: selected ? FontWeight.w600 : FontWeight.w400,
                color: selected ? cs.primary : AppPalette.inkSecondary,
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
              min: _shape == StepShape.ring && i == 0 ? 0 : kMinInputValue,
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

  Widget _result(ForgingProvider p, BilletSolution? solution) {
    if (solution == null) {
      return Container(
        padding: const EdgeInsets.all(kCardPadding),
        decoration: appCardDecoration(),
        child: Text(
          '请填写有效的成品尺寸与毛坯条件',
          style: AppTextStyles.body.copyWith(
            color: AppPalette.inkSecondary,
          ),
        ),
      );
    }
    final shapeLabel = solution.isSquare ? '方坯' : '圆坯';
    final sideLabel = solution.isSquare ? '边长' : '直径';
    return Container(
      padding: const EdgeInsets.all(kCardPadding),
      decoration: appCardDecoration(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            '所需毛坯重量',
            style: AppTextStyles.label.copyWith(
              color: AppPalette.inkTertiary,
            ),
          ),
          const SizedBox(height: 2),
          Text.rich(
            TextSpan(
              children: [
                TextSpan(
                  text: p.formatDisplayWeight(solution.weightKg).split(' ').first,
                  style: AppTextStyles.value(
                    size: 26,
                    weight: FontWeight.w700,
                  ),
                ),
                TextSpan(
                  text: ' ${p.formatDisplayWeight(solution.weightKg).split(' ').skip(1).join(' ')}',
                  style: AppTextStyles.caption.copyWith(
                    fontWeight: FontWeight.w600,
                    color: AppPalette.inkTertiary,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 10),
          const Divider(height: 1),
          const SizedBox(height: 10),
          Text(
            '推荐毛坯 $shapeLabel $sideLabel '
            '${formatDimension(solution.sideOrDiameter, p.displayPrecision)}'
            ' × 长度 ${formatDimension(solution.length, p.displayPrecision)} mm',
            style: AppTextStyles.body.copyWith(
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            '毛坯体积 ${formatWeightText(solution.billetVolume)} mm³ · '
            '成品净重 ${p.formatDisplayWeight(solution.targetVolume * p.density * 1e-6)}',
            style: AppTextStyles.caption.copyWith(
              color: AppPalette.inkTertiary,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            '按当前牌号 ${p.alloyGradeName}（${p.density.toStringAsFixed(2)} g/cm³）'
            '与损耗 ${_lossPercent.toStringAsFixed(1)}% 计算',
            style: AppTextStyles.caption.copyWith(
              color: AppPalette.inkTertiary,
            ),
          ),
        ],
      ),
    );
  }
}
