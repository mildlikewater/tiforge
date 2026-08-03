import 'dart:math' as math;
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

enum ShapeType { square, round }

enum ParamType { weight, side, length }

enum WeightUnit { kg, g }

enum ProcessMode { single, doublePass, triplePass }

/// 镦拔序列中的一步（镦粗或拔长）。
class ForgingSequenceStep {
  ForgingSequenceStep({required this.isUpsetting});

  final bool isUpsetting;
  double area = 0;
  double length = 0;
  double k = 1;
}

/// 钛合金牌号及密度 (g/cm³)。
class AlloyGrade {
  const AlloyGrade(this.name, this.density);

  final String name;
  final double density;
}

/// 默认牌号列表（用户可在设置页增删改，改动会持久化）。
const List<AlloyGrade> kDefaultAlloyGrades = [
  AlloyGrade('TA1', 4.51),
  AlloyGrade('TA2', 4.51),
  AlloyGrade('TA16', 4.49),
  AlloyGrade('TA18', 4.47),
  AlloyGrade('TA22', 4.50),
  AlloyGrade('TA31', 4.50),
  AlloyGrade('TB9', 4.82),
  AlloyGrade('TC4', 4.43),
  AlloyGrade('TC6', 4.50),
  AlloyGrade('TC11', 4.48),
  AlloyGrade('TC18', 4.65),
];

/// 理论重量显示：超过 4 位时按 3 位一组用空格分隔（如 1 623 600）。
String formatWeightText(double v) {
  if (!v.isFinite) return '';
  final rounded = v.round();
  final neg = rounded < 0 ? '-' : '';
  final digits = rounded.abs().toString();
  if (digits.length <= 4) return '$neg$digits';
  final buf = StringBuffer(neg);
  for (var i = 0; i < digits.length; i++) {
    buf.write(digits[i]);
    final remaining = digits.length - i - 1;
    if (remaining > 0 && remaining % 3 == 0) buf.write(' ');
  }
  return buf.toString();
}

class ForgingProvider extends ChangeNotifier {
  // === Base Material Parameters ===
  double _weight = 0.0;
  double _sideOrDiameter = 0.0;
  double _length = 0.0;
  ShapeType _shapeType = ShapeType.square;

  // === LIFO Tracking (most recent first) ===
  final List<ParamType> _modOrder = [
    ParamType.side,
    ParamType.length,
    ParamType.weight,
  ];

  // === Process Order ===
  bool _upsetFirst = true;

  // === Sequence ===
  ProcessMode _processMode = ProcessMode.single;
  final List<ForgingSequenceStep> _seqSteps = [];
  final List<bool> _seqStepIsSquare = [];

  // === Settings: side/diameter bounds (mm) ===
  bool _autoBounds = true;
  double _minSideOrDiameter = 500.0;
  double _maxSideOrDiameter = 800.0;
  int _sliderStep = 5;
  int _displayRounding = 1;
  double _kWarningLow = 1.5;
  double _kWarningHigh = 2.5;
  double _density = 4.51;
  String _alloyGradeName = kDefaultAlloyGrades.first.name;
  List<AlloyGrade> _alloyGrades = List.of(kDefaultAlloyGrades);
  WeightUnit _weightUnit = WeightUnit.kg;
  bool _settingsLoaded = false;

  static const double _targetK = 2.0;

  // ==================== Getters ====================

  double get weight => _weight;
  double get sideOrDiameter => _sideOrDiameter;
  double get length => _length;
  ShapeType get shapeType => _shapeType;
  bool get isSquare => _shapeType == ShapeType.square;
  List<ParamType> get modOrder => List.unmodifiable(_modOrder);
  bool get upsetFirst => _upsetFirst;
  ProcessMode get processMode => _processMode;
  List<ForgingSequenceStep> get sequenceSteps => List.unmodifiable(_seqSteps);
  int get sequenceStepCount => switch (_processMode) {
        ProcessMode.single => 2,
        ProcessMode.doublePass => 4,
        ProcessMode.triplePass => 6,
      };

  double get minSideOrDiameter => _minSideOrDiameter;
  double get maxSideOrDiameter => _maxSideOrDiameter;
  int get sliderStep => _sliderStep;
  int get displayRounding => _displayRounding;
  double get kWarningLow => _kWarningLow;
  double get kWarningHigh => _kWarningHigh;
  double get density => _density;
  bool get autoBounds => _autoBounds;
  String get alloyGradeName => _alloyGradeName;
  bool get isCustomGrade => _alloyGradeName == '自定义';
  List<AlloyGrade> get alloyGrades => List.unmodifiable(_alloyGrades);
  WeightUnit get weightUnit => _weightUnit;
  String get weightUnitLabel => _weightUnit == WeightUnit.g ? 'g' : 'kg';
  bool get settingsLoaded => _settingsLoaded;

  // === Computed ===

  double get baseArea {
    if (_sideOrDiameter <= 0) return 0;
    return isSquare
        ? _sideOrDiameter * _sideOrDiameter
        : math.pi * (_sideOrDiameter / 2) * (_sideOrDiameter / 2);
  }

  double get volume => baseArea * _length;

  bool get hasBaseValues => _weight > 0 && _sideOrDiameter > 0 && _length > 0;

  bool isParamActive(ParamType type) => _modOrder.indexOf(type) < 2;

  // === Static helpers ===

  static double _areaToSide(double area, bool isSquare) {
    if (area <= 0) return 0;
    return isSquare ? math.sqrt(area) : 2 * math.sqrt(area / math.pi);
  }

  static double _sideToArea(double side, bool isSquare) {
    if (side <= 0) return 0;
    return isSquare ? side * side : math.pi * (side / 2) * (side / 2);
  }

  // Display values (rounded per settings)
  double displayWeight() => _roundForDisplay(_weight);
  double displaySideOrDiameter() => _roundForDisplay(_sideOrDiameter);
  double displayLength() => _roundForDisplay(_length);

  /// 按当前重量单位显示理论重量（g 或 kg）。
  double displayWeightForUnit() => _weightUnit == WeightUnit.g
      ? _roundForDisplay(_weight * 1000)
      : displayWeight();

  /// 把按当前单位输入的值转换为内部使用的 kg。
  double weightInputToKg(double v) =>
      _weightUnit == WeightUnit.g ? v / 1000 : v;

  double _roundForDisplay(double v) {
    if (_displayRounding <= 0) return v;
    return (v / _displayRounding).round() * _displayRounding.toDouble();
  }

  // ==================== Settings Persistence ====================

  Future<void> loadSettings() async {
    final prefs = await SharedPreferences.getInstance();

    // LIFO 修改顺序
    final orderStr = prefs.getStringList('modOrder');
    if (orderStr != null && orderStr.length == 3) {
      final types = [
        for (final s in orderStr) _paramTypeFromName(s),
      ];
      if (types.every((t) => t != null) && types.toSet().length == 3) {
        _modOrder
          ..clear()
          ..addAll(types.cast<ParamType>());
      }
    }

    _weight = prefs.getDouble('baseWeight') ?? 0;
    _sideOrDiameter = prefs.getDouble('baseSide') ?? 0;
    _length = prefs.getDouble('baseLength') ?? 0;
    _shapeType = prefs.getString('baseShape') == 'round'
        ? ShapeType.round
        : ShapeType.square;

    _upsetFirst = prefs.getBool('upsetFirst') ?? true;
    _processMode = switch (prefs.getString('processMode')) {
      'doublePass' => ProcessMode.doublePass,
      'triplePass' => ProcessMode.triplePass,
      _ => ProcessMode.single,
    };

    _minSideOrDiameter = prefs.getDouble('minSide') ?? 500.0;
    _maxSideOrDiameter = prefs.getDouble('maxSide') ?? 800.0;
    _sliderStep = prefs.getInt('sliderStep') ?? 5;
    _displayRounding = prefs.getInt('displayRounding') ?? 1;
    _kWarningLow = prefs.getDouble('kWarningLow') ?? 1.5;
    _kWarningHigh = prefs.getDouble('kWarningHigh') ?? 2.5;
    _density = prefs.getDouble('density') ?? 4.51;
    _autoBounds = prefs.getBool('autoBounds') ?? true;

    // 自定义牌号列表
    final savedGrades = prefs.getStringList('alloyGrades');
    if (savedGrades != null && savedGrades.isNotEmpty) {
      final parsed = <AlloyGrade>[];
      for (final entry in savedGrades) {
        final parts = entry.split('|');
        if (parts.length == 2) {
          final d = double.tryParse(parts[1]);
          if (d != null && d > 0 && parts[0].trim().isNotEmpty) {
            parsed.add(AlloyGrade(parts[0].trim(), d));
          }
        }
      }
      if (parsed.isNotEmpty) _alloyGrades = parsed;
    }

    final savedGrade = prefs.getString('alloyGrade');
    if (savedGrade != null) {
      final match = _alloyGrades.where((g) => g.name == savedGrade);
      if (match.isNotEmpty) {
        _alloyGradeName = match.first.name;
        _density = match.first.density;
      } else {
        _alloyGradeName = '自定义';
      }
    }

    _weightUnit =
        prefs.getString('weightUnit') == 'g' ? WeightUnit.g : WeightUnit.kg;

    // 序列各步形状
    _seqStepIsSquare.clear();
    final shapes = prefs.getStringList('seqStepShapes');
    if (shapes != null) {
      _seqStepIsSquare.addAll([
        for (final s in shapes) s != 'round',
      ]);
    }

    if (_autoBounds && _sideOrDiameter > 0) {
      _applyAutoBounds();
    }

    _recalculatePassive();
    _recalculateSequence();
    _settingsLoaded = true;
    notifyListeners();
  }

  Future<void> _saveSetting(String key, dynamic value) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      if (value is double) {
        await prefs.setDouble(key, value);
      } else if (value is int) {
        await prefs.setInt(key, value);
      } else if (value is bool) {
        await prefs.setBool(key, value);
      } else if (value is String) {
        await prefs.setString(key, value);
      } else if (value is List<String>) {
        await prefs.setStringList(key, value);
      }
    } catch (_) {
      // 持久化失败不应影响正常使用。
    }
  }

  ParamType? _paramTypeFromName(String s) => switch (s) {
        'weight' => ParamType.weight,
        'side' => ParamType.side,
        'length' => ParamType.length,
        _ => null,
      };

  String _paramTypeName(ParamType t) => switch (t) {
        ParamType.weight => 'weight',
        ParamType.side => 'side',
        ParamType.length => 'length',
      };

  void _saveBaseParams() {
    _saveSetting('baseWeight', _weight);
    _saveSetting('baseSide', _sideOrDiameter);
    _saveSetting('baseLength', _length);
    _saveSetting('baseShape', isSquare ? 'square' : 'round');
    _saveSetting('modOrder', [
      for (final t in _modOrder) _paramTypeName(t),
    ]);
  }

  // ==================== Settings Setters ====================

  void setAutoBounds(bool v) {
    if (_autoBounds == v) return;
    _autoBounds = v;
    _saveSetting('autoBounds', v);
    if (v) {
      _applyAutoBounds();
      _recalculateSequence();
    }
    notifyListeners();
  }

  /// 根据毛坯边长自动推算合适的边长/直径范围：
  /// 最小/最大各允许约 sqrt(kWarningHigh) 倍的拔长/镦粗余量。
  void _applyAutoBounds() {
    if (!_autoBounds || _sideOrDiameter <= 0) return;
    final factor = math.sqrt(_kWarningHigh);
    const roundTo = 10.0;
    final newMin = math.max(
      1.0,
      (_sideOrDiameter / factor / roundTo).round() * roundTo,
    );
    var newMax = (_sideOrDiameter * factor / roundTo).round() * roundTo;
    if (newMax <= newMin) newMax = newMin + roundTo;
    _minSideOrDiameter = newMin;
    _maxSideOrDiameter = newMax;
    _saveSetting('minSide', _minSideOrDiameter);
    _saveSetting('maxSide', _maxSideOrDiameter);
  }

  void setMinSideOrDiameter(double v) {
    if (v >= _maxSideOrDiameter || v <= 0) return;
    _minSideOrDiameter = v;
    _saveSetting('minSide', v);
    _recalculateSequence();
    notifyListeners();
  }

  void setMaxSideOrDiameter(double v) {
    if (v <= _minSideOrDiameter) return;
    _maxSideOrDiameter = v;
    _saveSetting('maxSide', v);
    _recalculateSequence();
    notifyListeners();
  }

  void setSliderStep(int v) {
    _sliderStep = v;
    _saveSetting('sliderStep', v);
    notifyListeners();
  }

  void setDisplayRounding(int v) {
    _displayRounding = v;
    _saveSetting('displayRounding', v);
    notifyListeners();
  }

  void setKWarningLow(double v) {
    if (v >= _kWarningHigh) return;
    _kWarningLow = v;
    _saveSetting('kWarningLow', v);
    notifyListeners();
  }

  void setKWarningHigh(double v) {
    if (v <= _kWarningLow) return;
    _kWarningHigh = v;
    _saveSetting('kWarningHigh', v);
    notifyListeners();
  }

  void setDensity(double v) {
    if (v <= 0) return;
    _density = v;
    _alloyGradeName = '自定义';
    _saveSetting('density', v);
    _saveSetting('alloyGrade', _alloyGradeName);
    _recalculatePassive();
    _recalculateSequence();
    notifyListeners();
  }

  // ==================== Alloy Grades ====================

  void setAlloyGrade(AlloyGrade grade) {
    if (_alloyGradeName == grade.name) return;
    _alloyGradeName = grade.name;
    _density = grade.density;
    _saveSetting('alloyGrade', grade.name);
    _saveSetting('density', grade.density);
    _recalculatePassive();
    _recalculateSequence();
    notifyListeners();
  }

  void addAlloyGrade(String name, double density) {
    final trimmed = name.trim();
    if (trimmed.isEmpty || density <= 0) return;
    if (_alloyGrades.any((g) => g.name == trimmed)) return;
    _alloyGrades = [..._alloyGrades, AlloyGrade(trimmed, density)];
    _saveAlloyGrades();
    notifyListeners();
  }

  void updateAlloyGrade(String oldName, String newName, double density) {
    final idx = _alloyGrades.indexWhere((g) => g.name == oldName);
    if (idx < 0) return;
    final trimmed = newName.trim();
    if (trimmed.isEmpty || density <= 0) return;
    if (trimmed != oldName && _alloyGrades.any((g) => g.name == trimmed)) {
      return;
    }
    _alloyGrades = [..._alloyGrades]..[idx] = AlloyGrade(trimmed, density);
    _saveAlloyGrades();
    if (_alloyGradeName == oldName) {
      _alloyGradeName = trimmed;
      _density = density;
      _saveSetting('alloyGrade', trimmed);
      _saveSetting('density', density);
      _recalculatePassive();
      _recalculateSequence();
    }
    notifyListeners();
  }

  void removeAlloyGrade(String name) {
    if (_alloyGrades.length <= 1) return;
    final idx = _alloyGrades.indexWhere((g) => g.name == name);
    if (idx < 0) return;
    _alloyGrades = [..._alloyGrades]..removeAt(idx);
    _saveAlloyGrades();
    if (_alloyGradeName == name) {
      _alloyGradeName = '自定义';
      _saveSetting('alloyGrade', _alloyGradeName);
    }
    notifyListeners();
  }

  void _saveAlloyGrades() {
    _saveSetting('alloyGrades', [
      for (final g in _alloyGrades) '${g.name}|${g.density}',
    ]);
  }

  void toggleWeightUnit() {
    _weightUnit =
        _weightUnit == WeightUnit.kg ? WeightUnit.g : WeightUnit.kg;
    _saveSetting('weightUnit', _weightUnit == WeightUnit.g ? 'g' : 'kg');
    notifyListeners();
  }

  // ==================== Base Parameter Setters ====================

  void setWeight(double w) {
    if (w < 0) return;
    _weight = w;
    _bumpModOrder(ParamType.weight);
    _recalculatePassive();
    _recalculateSequence();
    notifyListeners();
  }

  void setSideOrDiameter(double v) {
    if (v < 0) return;
    _sideOrDiameter = v;
    _bumpModOrder(ParamType.side);
    _recalculatePassive();
    if (_autoBounds) {
      _applyAutoBounds();
    }
    _recalculateSequence();
    notifyListeners();
  }

  void setLength(double l) {
    if (l < 0) return;
    _length = l;
    _bumpModOrder(ParamType.length);
    _recalculatePassive();
    _recalculateSequence();
    notifyListeners();
  }

  void setShapeType(ShapeType type) {
    if (_shapeType == type) return;
    _shapeType = type;
    _recalculatePassive();
    _recalculateSequence();
    notifyListeners();
  }

  // ==================== Process Order ====================

  void setUpsetFirst(bool v) {
    if (_upsetFirst == v) return;
    _upsetFirst = v;
    _saveSetting('upsetFirst', v);
    _recalculateSequence();
    notifyListeners();
  }

  void setProcessMode(ProcessMode mode) {
    if (_processMode == mode) return;
    _processMode = mode;
    _saveSetting('processMode', switch (mode) {
      ProcessMode.single => 'single',
      ProcessMode.doublePass => 'doublePass',
      ProcessMode.triplePass => 'triplePass',
    });
    _recalculateSequence();
    notifyListeners();
  }

  // ==================== LIFO ====================

  void _bumpModOrder(ParamType type) {
    _modOrder.remove(type);
    _modOrder.insert(0, type);
  }

  void _recalculatePassive() {
    final passive = _modOrder[2];

    switch (passive) {
      case ParamType.weight:
        if (_sideOrDiameter > 0 && _length > 0) {
          _weight = baseArea * _length * _density * 1e-6;
        }
        break;
      case ParamType.side:
        if (_weight > 0 && _length > 0 && _density > 0) {
          final a = _weight / (_length * _density * 1e-6);
          _sideOrDiameter = isSquare
              ? math.sqrt(a)
              : 2 * math.sqrt(a / math.pi);
        }
        break;
      case ParamType.length:
        if (_weight > 0 && _sideOrDiameter > 0 && _density > 0) {
          _length = _weight / (baseArea * _density * 1e-6);
        }
        break;
    }
    _saveBaseParams();
  }

  // ==================== Sequence Logic ====================

  bool sequenceStepIsSquare(int index) {
    if (index < 0 || index >= _seqStepIsSquare.length) return isSquare;
    return _seqStepIsSquare[index];
  }

  double sequenceStepSide(int index) {
    if (index < 0 || index >= _seqSteps.length) return 0;
    return _areaToSide(_seqSteps[index].area, sequenceStepIsSquare(index));
  }

  double sequenceStepSideMin(int index) {
    final b = _sequenceStepAreaBounds(index);
    return b == null ? 0 : _areaToSide(b.$1, sequenceStepIsSquare(index));
  }

  double sequenceStepSideMax(int index) {
    final b = _sequenceStepAreaBounds(index);
    return b == null ? 0 : _areaToSide(b.$2, sequenceStepIsSquare(index));
  }

  double sequenceStepLengthMin(int index) {
    final b = _sequenceStepAreaBounds(index);
    if (b == null || volume <= 0) return 0;
    return volume / b.$2;
  }

  double sequenceStepLengthMax(int index) {
    final b = _sequenceStepAreaBounds(index);
    if (b == null || volume <= 0) return 0;
    return volume / b.$1;
  }

  bool sequenceStepRangeValid(int index) =>
      _sequenceStepAreaBounds(index) != null;

  /// 某一步的面积有效范围：设备限制与工序方向（镦粗只增、拔长只减）
  /// 的交集。范围不存在（min > max）时返回 null，表示该工序不可行。
  (double, double)? _sequenceStepAreaBounds(int index) {
    if (!hasBaseValues || index < 0 || index >= _seqSteps.length) return null;
    final step = _seqSteps[index];
    final isSq = sequenceStepIsSquare(index);
    final prevArea = index == 0 ? baseArea : _seqSteps[index - 1].area;
    final minA = _sideToArea(_minSideOrDiameter, isSq);
    final maxA = _sideToArea(_maxSideOrDiameter, isSq);

    if (step.isUpsetting) {
      final lo = math.max(minA, prevArea);
      final hi = maxA;
      return lo <= hi ? (lo, hi) : null;
    } else {
      final lo = minA;
      final hi = math.min(maxA, prevArea);
      return lo <= hi ? (lo, hi) : null;
    }
  }

  void _recalculateSequence() {
    _seqSteps.clear();
    final count = sequenceStepCount;
    if (count == 0 || !hasBaseValues) {
      _seqStepIsSquare.clear();
      return;
    }

    // 保留已有各步形状选择，新增步骤默认跟随毛坯形状。
    final oldShapes = List<bool>.from(_seqStepIsSquare);
    _seqStepIsSquare.clear();
    for (var i = 0; i < count; i++) {
      final isUp = _upsetFirst ? i.isEven : i.isOdd;
      _seqSteps.add(ForgingSequenceStep(isUpsetting: isUp));
      _seqStepIsSquare.add(i < oldShapes.length ? oldShapes[i] : isSquare);
    }
    _saveSeqShapes();
    _recomputeSequenceFrom(0);
  }

  void _saveSeqShapes() {
    _saveSetting('seqStepShapes', [
      for (final s in _seqStepIsSquare) s ? 'square' : 'round',
    ]);
  }

  void _recomputeSequenceFrom(int fromIndex) {
    for (var i = fromIndex; i < _seqSteps.length; i++) {
      final step = _seqSteps[i];
      final prevArea = i == 0 ? baseArea : _seqSteps[i - 1].area;
      final bounds = _sequenceStepAreaBounds(i);
      if (bounds == null) {
        step.area = prevArea;
      } else {
        final target =
            step.isUpsetting ? prevArea * _targetK : prevArea / _targetK;
        step.area = target.clamp(bounds.$1, bounds.$2);
      }
      step.length = volume / step.area;
      step.k = step.isUpsetting ? step.area / prevArea : prevArea / step.area;
    }
  }

  void setSequenceStepShape(int index, ShapeType type) {
    if (index < 0 || index >= _seqSteps.length) return;
    _seqStepIsSquare[index] = type == ShapeType.square;
    _saveSeqShapes();

    final step = _seqSteps[index];
    final prevArea = index == 0 ? baseArea : _seqSteps[index - 1].area;
    final bounds = _sequenceStepAreaBounds(index);
    if (bounds == null) {
      step.area = prevArea;
    } else {
      // 形状切换保持截面面积不变，仅按新形状钳制到有效范围。
      step.area = step.area.clamp(bounds.$1, bounds.$2);
    }
    step.length = volume / step.area;
    step.k = step.isUpsetting ? step.area / prevArea : prevArea / step.area;
    _recomputeSequenceFrom(index + 1);
    notifyListeners();
  }

  void setSequenceStepSide(int index, double sideOrDiam) {
    if (!hasBaseValues || index < 0 || index >= _seqSteps.length) return;
    final bounds = _sequenceStepAreaBounds(index);
    if (bounds == null) return;

    final isSq = sequenceStepIsSquare(index);
    final clamped = sideOrDiam.clamp(
      sequenceStepSideMin(index),
      sequenceStepSideMax(index),
    );
    final step = _seqSteps[index];
    step.area = _sideToArea(clamped, isSq);
    step.length = volume / step.area;
    final prevArea = index == 0 ? baseArea : _seqSteps[index - 1].area;
    step.k = step.isUpsetting ? step.area / prevArea : prevArea / step.area;
    _recomputeSequenceFrom(index + 1);
    notifyListeners();
  }

  void setSequenceStepLength(int index, double len) {
    if (!hasBaseValues || len <= 0 || index < 0 || index >= _seqSteps.length) {
      return;
    }
    final bounds = _sequenceStepAreaBounds(index);
    if (bounds == null) return;

    final isSq = sequenceStepIsSquare(index);
    var a = volume / len;
    var side = _areaToSide(a, isSq);
    side = side.clamp(sequenceStepSideMin(index), sequenceStepSideMax(index));
    final step = _seqSteps[index];
    step.area = _sideToArea(side, isSq);
    step.length = volume / step.area;
    final prevArea = index == 0 ? baseArea : _seqSteps[index - 1].area;
    step.k = step.isUpsetting ? step.area / prevArea : prevArea / step.area;
    _recomputeSequenceFrom(index + 1);
    notifyListeners();
  }
}
