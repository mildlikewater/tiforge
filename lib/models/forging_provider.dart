import 'dart:math' as math;
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

enum ShapeType { square, round }

enum ParamType { weight, side, length }

enum WeightUnit { kg, g }

enum ProcessMode { single, doublePass, triplePass }

/// 多道次镦拔序列中的一步（镦粗或拔长）。
class ForgingSequenceStep {
  ForgingSequenceStep({required this.isUpsetting});

  final bool isUpsetting;
  double area = 0;
  double length = 0;
  double k = 1;
}

/// 常见钛合金牌号及其典型密度 (g/cm³)。
/// 密度可在设置页手动微调，手动修改后牌号显示为“自定义”。
class AlloyGrade {
  const AlloyGrade(this.name, this.density);

  final String name;
  final double density;
}

const List<AlloyGrade> kAlloyGrades = [
  AlloyGrade('纯钛 (TA1/TA2/TA3)', 4.51),
  AlloyGrade('TC4 (Ti-6Al-4V)', 4.43),
  AlloyGrade('TC4ELI', 4.43),
  AlloyGrade('TC11', 4.48),
  AlloyGrade('TC17', 4.65),
  AlloyGrade('TB6', 4.65),
];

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

  // === Multi-pass Sequence ===
  ProcessMode _processMode = ProcessMode.single;
  final List<ForgingSequenceStep> _seqSteps = [];

  // === Card 1 State ===
  double _card1Area = 0.0;
  double _card1Length = 0.0;
  double _card1K = 1.0;
  bool _card1IsSquare = true;

  // === Card 2 State ===
  double _card2Area = 0.0;
  double _card2Length = 0.0;
  double _card2K = 1.0;
  bool _card2IsSquare = true;

  // === Settings: side/diameter bounds (mm) ===
  double _minSideOrDiameter = 500.0;
  double _maxSideOrDiameter = 800.0;
  int _sliderStep = 5;
  int _displayRounding = 1;
  double _kWarningLow = 1.5;
  double _kWarningHigh = 2.5;
  double _density = 4.51;
  String _alloyGradeName = kAlloyGrades.first.name;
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
  bool get isMultiMode => _processMode != ProcessMode.single;
  List<ForgingSequenceStep> get sequenceSteps => List.unmodifiable(_seqSteps);
  int get sequenceStepCount => switch (_processMode) {
        ProcessMode.single => 0,
        ProcessMode.doublePass => 4,
        ProcessMode.triplePass => 6,
      };

  double get card1Area => _card1Area;
  double get card1Length => _card1Length;
  double get card1K => _card1K;

  double get card2Area => _card2Area;
  double get card2Length => _card2Length;
  double get card2K => _card2K;

  double get minSideOrDiameter => _minSideOrDiameter;
  double get maxSideOrDiameter => _maxSideOrDiameter;
  int get sliderStep => _sliderStep;
  int get displayRounding => _displayRounding;
  double get kWarningLow => _kWarningLow;
  double get kWarningHigh => _kWarningHigh;
  double get density => _density;
  String get alloyGradeName => _alloyGradeName;
  bool get isCustomGrade => _alloyGradeName == '自定义';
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

  bool get card1IsSquare => _card1IsSquare;
  bool get card2IsSquare => _card2IsSquare;

  bool get card1IsUpsetting => _upsetFirst;
  bool get card2IsUpsetting => !_upsetFirst;

  // Per-card area bounds derived from side/diameter settings
  double get _card1MinArea => _sideToArea(_minSideOrDiameter, _card1IsSquare);
  double get _card1MaxArea => _sideToArea(_maxSideOrDiameter, _card1IsSquare);
  double get _card2MinArea => _sideToArea(_minSideOrDiameter, _card2IsSquare);
  double get _card2MaxArea => _sideToArea(_maxSideOrDiameter, _card2IsSquare);

  // Effective per-card area bounds: the intersection of the equipment
  // side/diameter limits and the physical direction of the operation.
  // Upsetting must grow the cross-section (area >= reference), drawing must
  // shrink it (area <= reference), otherwise the operation is impossible.
  double get card1AreaMinEffective {
    if (!hasBaseValues) return 0;
    return card1IsUpsetting
        ? math.max(_card1MinArea, baseArea)
        : _card1MinArea;
  }

  double get card1AreaMaxEffective {
    if (!hasBaseValues) return 0;
    return card1IsUpsetting
        ? _card1MaxArea
        : math.min(_card1MaxArea, baseArea);
  }

  double get card2AreaMinEffective {
    if (!hasBaseValues || _card1Area <= 0) return 0;
    return card2IsUpsetting
        ? math.max(_card2MinArea, _card1Area)
        : _card2MinArea;
  }

  double get card2AreaMaxEffective {
    if (!hasBaseValues || _card1Area <= 0) return 0;
    return card2IsUpsetting
        ? _card2MaxArea
        : math.min(_card2MaxArea, _card1Area);
  }

  /// Whether the operation can be performed within the configured limits
  /// (i.e. the effective area bounds are not inverted).
  bool get card1RangeValid =>
      hasBaseValues &&
      card1AreaMinEffective > 0 &&
      card1AreaMinEffective <= card1AreaMaxEffective;

  bool get card2RangeValid =>
      hasBaseValues &&
      card2AreaMinEffective > 0 &&
      card2AreaMinEffective <= card2AreaMaxEffective;

  // Card side/diameter (derived from area, per-card shape)
  double get card1SideOrDiameter => _areaToSide(_card1Area, _card1IsSquare);
  double get card2SideOrDiameter => _areaToSide(_card2Area, _card2IsSquare);

  // Side/diameter slider bounds (per-card, effective for the operation)
  double get card1SideMin => _areaToSide(card1AreaMinEffective, _card1IsSquare);
  double get card1SideMax => _areaToSide(card1AreaMaxEffective, _card1IsSquare);
  double get card2SideMin => _areaToSide(card2AreaMinEffective, _card2IsSquare);
  double get card2SideMax => _areaToSide(card2AreaMaxEffective, _card2IsSquare);

  // Dynamic length slider bounds (per-card, derived from effective area bounds)
  double get card1LengthMin {
    if (!card1RangeValid || volume <= 0) return 0;
    return volume / card1AreaMaxEffective;
  }

  double get card1LengthMax {
    if (!card1RangeValid || volume <= 0) return 0;
    return volume / card1AreaMinEffective;
  }

  double get card2LengthMin {
    if (!card2RangeValid || volume <= 0) return 0;
    return volume / card2AreaMaxEffective;
  }

  double get card2LengthMax {
    if (!card2RangeValid || volume <= 0) return 0;
    return volume / card2AreaMinEffective;
  }

  // === Multi-pass sequence step accessors ===

  double sequenceStepSide(int index) {
    if (index < 0 || index >= _seqSteps.length) return 0;
    return _areaToSide(_seqSteps[index].area, isSquare);
  }

  double sequenceStepSideMin(int index) {
    final b = _sequenceStepAreaBounds(index);
    return b == null ? 0 : _areaToSide(b.$1, isSquare);
  }

  double sequenceStepSideMax(int index) {
    final b = _sequenceStepAreaBounds(index);
    return b == null ? 0 : _areaToSide(b.$2, isSquare);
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
  double displayCard1Area() => _roundForDisplay(_card1Area);
  double displayCard1Length() => _roundForDisplay(_card1Length);
  double displayCard2Area() => _roundForDisplay(_card2Area);
  double displayCard2Length() => _roundForDisplay(_card2Length);
  double displayCard1SideOrDiameter() => _roundForDisplay(card1SideOrDiameter);
  double displayCard2SideOrDiameter() => _roundForDisplay(card2SideOrDiameter);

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
    _minSideOrDiameter = prefs.getDouble('minSide') ?? 500.0;
    _maxSideOrDiameter = prefs.getDouble('maxSide') ?? 800.0;
    _sliderStep = prefs.getInt('sliderStep') ?? 5;
    _displayRounding = prefs.getInt('displayRounding') ?? 1;
    _kWarningLow = prefs.getDouble('kWarningLow') ?? 1.5;
    _kWarningHigh = prefs.getDouble('kWarningHigh') ?? 2.5;
    _density = prefs.getDouble('density') ?? 4.51;
    final savedGrade = prefs.getString('alloyGrade');
    if (savedGrade != null) {
      AlloyGrade? match;
      for (final g in kAlloyGrades) {
        if (g.name == savedGrade) {
          match = g;
          break;
        }
      }
      if (match != null) {
        _alloyGradeName = match.name;
        _density = match.density;
      } else {
        _alloyGradeName = '自定义';
      }
    }
    _weightUnit =
        prefs.getString('weightUnit') == 'g' ? WeightUnit.g : WeightUnit.kg;
    _settingsLoaded = true;
    notifyListeners();
  }

  Future<void> _saveSetting(String key, dynamic value) async {
    final prefs = await SharedPreferences.getInstance();
    if (value is double) {
      await prefs.setDouble(key, value);
    } else if (value is int) {
      await prefs.setInt(key, value);
    }
  }

  // ==================== Settings Setters ====================

  void setMinSideOrDiameter(double v) {
    if (v >= _maxSideOrDiameter || v <= 0) return;
    _minSideOrDiameter = v;
    _saveSetting('minSide', v);
    _clampCardsToBounds();
    _recalculateSequence();
    notifyListeners();
  }

  void setMaxSideOrDiameter(double v) {
    if (v <= _minSideOrDiameter) return;
    _maxSideOrDiameter = v;
    _saveSetting('maxSide', v);
    _clampCardsToBounds();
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
    _recalculateCards();
    _recalculateSequence();
    notifyListeners();
  }

  void setAlloyGrade(AlloyGrade grade) {
    if (_alloyGradeName == grade.name) return;
    _alloyGradeName = grade.name;
    _density = grade.density;
    _saveSetting('alloyGrade', grade.name);
    _saveSetting('density', grade.density);
    _recalculatePassive();
    _recalculateCards();
    _recalculateSequence();
    notifyListeners();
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
    _recalculateCards();
    _recalculateSequence();
    notifyListeners();
  }

  void setSideOrDiameter(double v) {
    if (v < 0) return;
    _sideOrDiameter = v;
    _bumpModOrder(ParamType.side);
    _recalculatePassive();
    _recalculateCards();
    _recalculateSequence();
    notifyListeners();
  }

  void setLength(double l) {
    if (l < 0) return;
    _length = l;
    _bumpModOrder(ParamType.length);
    _recalculatePassive();
    _recalculateCards();
    _recalculateSequence();
    notifyListeners();
  }

  void setShapeType(ShapeType type) {
    if (_shapeType == type) return;
    _shapeType = type;
    _recalculatePassive();
    _recalculateCards();
    _recalculateSequence();
    notifyListeners();
  }

  void setCard1ShapeType(ShapeType type) {
    _card1IsSquare = type == ShapeType.square;
    if (hasBaseValues) {
      if (card1RangeValid) {
        _card1Area = _card1Area.clamp(
          card1AreaMinEffective,
          card1AreaMaxEffective,
        );
        _card1Length = volume / _card1Area;
        _card1K = card1IsUpsetting ? _card1Area / baseArea : baseArea / _card1Area;
      } else {
        _card1Area = baseArea;
        _card1Length = volume / _card1Area;
        _card1K = 1.0;
      }
      _recalculateCard2();
    }
    notifyListeners();
  }

  void setCard2ShapeType(ShapeType type) {
    _card2IsSquare = type == ShapeType.square;
    if (hasBaseValues) {
      if (card2RangeValid) {
        _card2Area = _card2Area.clamp(
          card2AreaMinEffective,
          card2AreaMaxEffective,
        );
        _card2Length = volume / _card2Area;
        _card2K = card2IsUpsetting
            ? _card2Area / _card1Area
            : _card1Area / _card2Area;
      } else {
        _card2Area = _card1Area;
        _card2Length = volume / _card2Area;
        _card2K = 1.0;
      }
    }
    notifyListeners();
  }

  // ==================== Process Order ====================

  void setUpsetFirst(bool v) {
    if (_upsetFirst == v) return;
    _upsetFirst = v;
    _recalculateCards();
    _recalculateSequence();
    notifyListeners();
  }

  void setProcessMode(ProcessMode mode) {
    if (_processMode == mode) return;
    _processMode = mode;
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
  }

  // ==================== Card Logic ====================

  void _recalculateCards() {
    if (!hasBaseValues) {
      _card1Area = 0;
      _card1Length = 0;
      _card1K = 1.0;
      _card2Area = 0;
      _card2Length = 0;
      _card2K = 1.0;
      return;
    }

    final a0 = baseArea;
    final v = volume;

    // --- Card 1: clamp target area to the effective bounds ---
    if (card1RangeValid) {
      final targetA1 = card1IsUpsetting ? a0 * _targetK : a0 / _targetK;
      _card1Area = targetA1.clamp(
        card1AreaMinEffective,
        card1AreaMaxEffective,
      );
    } else {
      // The operation cannot be performed within the configured limits;
      // fall back to K = 1 (no change) instead of an inverted result.
      _card1Area = a0;
    }
    _card1Length = v / _card1Area;
    _card1K = card1IsUpsetting ? _card1Area / a0 : a0 / _card1Area;

    _recalculateCard2();
  }

  void _recalculateCard2() {
    if (!hasBaseValues) return;

    final v = volume;

    if (card2RangeValid) {
      final targetA2 = card2IsUpsetting
          ? _card1Area * _targetK
          : _card1Area / _targetK;
      _card2Area = targetA2.clamp(
        card2AreaMinEffective,
        card2AreaMaxEffective,
      );
    } else {
      _card2Area = _card1Area;
    }
    _card2Length = v / _card2Area;
    _card2K = card2IsUpsetting
        ? _card2Area / _card1Area
        : _card1Area / _card2Area;
  }

  void _clampCardsToBounds() {
    if (!hasBaseValues) return;
    final v = volume;
    final a0 = baseArea;

    if (card1RangeValid) {
      _card1Area = _card1Area.clamp(
        card1AreaMinEffective,
        card1AreaMaxEffective,
      );
    } else {
      _card1Area = a0;
    }
    _card1Length = v / _card1Area;
    _card1K = card1IsUpsetting ? _card1Area / a0 : a0 / _card1Area;

    if (card2RangeValid) {
      _card2Area = _card2Area.clamp(
        card2AreaMinEffective,
        card2AreaMaxEffective,
      );
    } else {
      _card2Area = _card1Area;
    }
    _card2Length = v / _card2Area;
    _card2K = card2IsUpsetting
        ? _card2Area / _card1Area
        : _card1Area / _card2Area;
  }

  // ==================== Card Slider Setters ====================

  void setCard1SideOrDiameter(double sideOrDiam) {
    if (!hasBaseValues || !card1RangeValid) return;
    final clamped = sideOrDiam.clamp(card1SideMin, card1SideMax);
    final a = _sideToArea(clamped, _card1IsSquare);
    _card1Area = a;
    _card1Length = volume / a;
    _card1K = card1IsUpsetting ? a / baseArea : baseArea / a;
    _recalculateCard2();
    notifyListeners();
  }

  void setCard2SideOrDiameter(double sideOrDiam) {
    if (!hasBaseValues || !card2RangeValid) return;
    final clamped = sideOrDiam.clamp(card2SideMin, card2SideMax);
    final a = _sideToArea(clamped, _card2IsSquare);
    _card2Area = a;
    _card2Length = volume / a;
    _card2K = card2IsUpsetting ? a / _card1Area : _card1Area / a;
    notifyListeners();
  }

  void setCard1Length(double len) {
    if (!hasBaseValues || !card1RangeValid || len <= 0) return;
    final v = volume;
    var a = v / len;
    var side = _areaToSide(a, _card1IsSquare);
    side = side.clamp(card1SideMin, card1SideMax);
    a = _sideToArea(side, _card1IsSquare);
    _card1Area = a;
    _card1Length = v / a;
    _card1K = card1IsUpsetting ? a / baseArea : baseArea / a;
    _recalculateCard2();
    notifyListeners();
  }

  void setCard2Length(double len) {
    if (!hasBaseValues || !card2RangeValid || len <= 0) return;
    final v = volume;
    var a = v / len;
    var side = _areaToSide(a, _card2IsSquare);
    side = side.clamp(card2SideMin, card2SideMax);
    a = _sideToArea(side, _card2IsSquare);
    _card2Area = a;
    _card2Length = v / a;
    _card2K = card2IsUpsetting ? a / _card1Area : _card1Area / a;
    notifyListeners();
  }

  // ==================== Multi-pass Sequence Logic ====================

  /// 某一步的面积有效范围：设备限制与工序方向（镦粗只增、拔长只减）
  /// 的交集。范围不存在（min > max）时返回 null，表示该工序不可行。
  (double, double)? _sequenceStepAreaBounds(int index) {
    if (!hasBaseValues || index < 0 || index >= _seqSteps.length) return null;
    final step = _seqSteps[index];
    final prevArea = index == 0 ? baseArea : _seqSteps[index - 1].area;
    final minA = _sideToArea(_minSideOrDiameter, isSquare);
    final maxA = _sideToArea(_maxSideOrDiameter, isSquare);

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
    if (_processMode == ProcessMode.single || !hasBaseValues) return;

    final count = sequenceStepCount;
    for (var i = 0; i < count; i++) {
      final isUp = _upsetFirst ? i.isEven : i.isOdd;
      _seqSteps.add(ForgingSequenceStep(isUpsetting: isUp));
    }
    _recomputeSequenceFrom(0);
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

  void setSequenceStepSide(int index, double sideOrDiam) {
    if (!hasBaseValues || index < 0 || index >= _seqSteps.length) return;
    final bounds = _sequenceStepAreaBounds(index);
    if (bounds == null) return;

    final clamped = sideOrDiam.clamp(
      sequenceStepSideMin(index),
      sequenceStepSideMax(index),
    );
    final step = _seqSteps[index];
    step.area = _sideToArea(clamped, isSquare);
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

    var a = volume / len;
    var side = _areaToSide(a, isSquare);
    side = side.clamp(sequenceStepSideMin(index), sequenceStepSideMax(index));
    final step = _seqSteps[index];
    step.area = _sideToArea(side, isSquare);
    step.length = volume / step.area;
    final prevArea = index == 0 ? baseArea : _seqSteps[index - 1].area;
    step.k = step.isUpsetting ? step.area / prevArea : prevArea / step.area;
    _recomputeSequenceFrom(index + 1);
    notifyListeners();
  }
}
