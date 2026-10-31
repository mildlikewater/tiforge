import 'package:flutter/foundation.dart';

import 'billet_solver.dart';
import 'forge_types.dart';
import 'sequence.dart';

/// 反算页的输入状态。
///
/// 只保留在本次运行内：切换页签不会丢失，退出软件后恢复默认值。
class SolverController extends ChangeNotifier {
  static const Map<StepShape, List<double>> _defaults = {
    StepShape.square: [500, 500],
    StepShape.round: [500, 500],
    StepShape.plate: [1000, 600, 300],
    StepShape.ring: [500, 800, 300],
    StepShape.stepped: [400, 300, 300, 500],
  };

  StepShape _shape = StepShape.plate;
  List<double> _values = List.of(_defaults[StepShape.plate]!);
  double _lossPercent = 0;

  BilletShape _billetShape = BilletShape.square;
  bool _sideActive = false;
  double _billetSide = 424;
  double _billetLength = 1000;

  final List<double> _plateDims = [1000, 600, 300];

  /// 板坯三格的使用顺序：越靠前越“主动”，最后一个由体积反推。
  final List<int> _plateOrder = [0, 1, 2];

  StepShape get shape => _shape;
  List<double> get values => List.unmodifiable(_values);
  double get lossPercent => _lossPercent;
  BilletShape get billetShape => _billetShape;
  bool get sideActive => _sideActive;
  double get billetSide => _billetSide;
  double get billetLength => _billetLength;
  List<double> get plateDims => List.unmodifiable(_plateDims);
  int get plateDerivedIndex => _plateOrder.last;

  /// 前两格为固定值（主动），最后一格为自动反推。
  bool plateDimActive(int index) => _plateOrder.indexOf(index) < 2;

  StepSnapshot get target => StepSnapshot(
    shape: _shape,
    values: List.of(_values),
    modOrder: [for (var i = 0; i < _values.length; i++) i],
  );

  void selectShape(StepShape shape) {
    if (shape == _shape) return;
    _shape = shape;
    _values = List.of(_defaults[shape] ?? const []);
    _refitPlate();
    notifyListeners();
  }

  void setValue(int index, double v) {
    if (index < 0 || index >= _values.length) return;
    _values[index] = v;
    _refitPlate();
    notifyListeners();
  }

  void setLoss(double v) {
    if (v == _lossPercent) return;
    _lossPercent = v;
    _refitPlate();
    notifyListeners();
  }

  void setBilletShape(BilletShape shape) {
    if (shape == _billetShape) return;
    _billetShape = shape;
    _refitPlate();
    notifyListeners();
  }

  void setBilletSide(double v) {
    _sideActive = true;
    _billetSide = v;
    notifyListeners();
  }

  void setBilletLength(double v) {
    _sideActive = false;
    _billetLength = v;
    notifyListeners();
  }

  void setPlateDim(int index, double v) {
    if (index < 0 || index > 2) return;
    _plateDims[index] = v;
    _plateOrder
      ..remove(index)
      ..insert(0, index);
    _refitPlate();
    notifyListeners();
  }

  /// 当前成品体积对应的所需毛坯体积（已扣损耗）。
  double? get billetVolume {
    final step = SequenceStep.fromSnapshot(target);
    final volume = step?.volume;
    if (volume == null || !volume.isFinite || volume <= 0) return null;
    if (!_lossPercent.isFinite ||
        _lossPercent < 0 ||
        _lossPercent >= 100) {
      return null;
    }
    final billet = volume / (1 - _lossPercent / 100);
    return billet.isFinite && billet > 0 ? billet : null;
  }

  BilletSolution? squareSolution(double density) {
    if (_billetShape == BilletShape.plate) return null;
    return BilletSolver.solve(
      target: target,
      density: density,
      lossPercent: _lossPercent,
      billetIsSquare: _billetShape == BilletShape.square,
      fixedLength: !_sideActive,
      fixedValue: _sideActive ? _billetSide : _billetLength,
    );
  }

  PlateBilletSolution? plateSolution(double density) {
    if (_billetShape != BilletShape.plate) return null;
    return BilletSolver.solvePlate(
      target: target,
      density: density,
      lossPercent: _lossPercent,
      dims: _plateDims,
      derivedIndex: _plateOrder.last,
    );
  }

  /// 用当前固定的两格反推最后一格；无法计算时保持原值。
  void _refitPlate() {
    if (_billetShape != BilletShape.plate) return;
    final volume = billetVolume;
    if (volume == null) return;
    final derived = _plateOrder.last;
    final fixed = [
      for (var i = 0; i < 3; i++)
        if (i != derived) _plateDims[i],
    ];
    if (fixed.any((v) => !v.isFinite || v <= 0)) return;
    final value = volume / (fixed[0] * fixed[1]);
    if (value.isFinite && value > 0) _plateDims[derived] = value;
  }
}
