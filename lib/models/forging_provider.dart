import 'dart:math' as math;
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

enum ShapeType { square, round }

enum ParamType { weight, side, length }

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

  // Card side/diameter (derived from area, per-card shape)
  double get card1SideOrDiameter => _areaToSide(_card1Area, _card1IsSquare);
  double get card2SideOrDiameter => _areaToSide(_card2Area, _card2IsSquare);

  // Side/diameter slider bounds (shared from settings)
  double get card1SideMin => _minSideOrDiameter;
  double get card1SideMax => _maxSideOrDiameter;
  double get card2SideMin => _minSideOrDiameter;
  double get card2SideMax => _maxSideOrDiameter;

  // Dynamic length slider bounds (per-card, derived from per-card area bounds)
  double get card1LengthMin {
    if (volume <= 0 || _card1MaxArea <= 0) return 0;
    return volume / _card1MaxArea;
  }

  double get card1LengthMax {
    if (volume <= 0 || _card1MinArea <= 0) return 0;
    return volume / _card1MinArea;
  }

  double get card2LengthMin {
    if (volume <= 0 || _card2MaxArea <= 0) return 0;
    return volume / _card2MaxArea;
  }

  double get card2LengthMax {
    if (volume <= 0 || _card2MinArea <= 0) return 0;
    return volume / _card2MinArea;
  }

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
    notifyListeners();
  }

  void setMaxSideOrDiameter(double v) {
    if (v <= _minSideOrDiameter) return;
    _maxSideOrDiameter = v;
    _saveSetting('maxSide', v);
    _clampCardsToBounds();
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
    _saveSetting('density', v);
    _recalculatePassive();
    _recalculateCards();
    notifyListeners();
  }

  // ==================== Base Parameter Setters ====================

  void setWeight(double w) {
    if (w < 0) return;
    _weight = w;
    _bumpModOrder(ParamType.weight);
    _recalculatePassive();
    _recalculateCards();
    notifyListeners();
  }

  void setSideOrDiameter(double v) {
    if (v < 0) return;
    _sideOrDiameter = v;
    _bumpModOrder(ParamType.side);
    _recalculatePassive();
    _recalculateCards();
    notifyListeners();
  }

  void setLength(double l) {
    if (l < 0) return;
    _length = l;
    _bumpModOrder(ParamType.length);
    _recalculatePassive();
    _recalculateCards();
    notifyListeners();
  }

  void setShapeType(ShapeType type) {
    if (_shapeType == type) return;
    _shapeType = type;
    _recalculatePassive();
    _recalculateCards();
    notifyListeners();
  }

  void setCard1ShapeType(ShapeType type) {
    _card1IsSquare = type == ShapeType.square;
    _recalculateCards();
    notifyListeners();
  }

  void setCard2ShapeType(ShapeType type) {
    _card2IsSquare = type == ShapeType.square;
    _recalculateCards();
    notifyListeners();
  }

  // ==================== Process Order ====================

  void setUpsetFirst(bool v) {
    if (_upsetFirst == v) return;
    _upsetFirst = v;
    _recalculateCards();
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

    // --- Card 1: clamp target side/diameter, then convert to area ---
    final targetA1 = card1IsUpsetting ? a0 * _targetK : a0 / _targetK;
    final targetSide1 = _areaToSide(targetA1, _card1IsSquare);
    final clampedSide1 = targetSide1.clamp(
      _minSideOrDiameter,
      _maxSideOrDiameter,
    );
    _card1Area = _sideToArea(clampedSide1, _card1IsSquare);
    _card1Length = v / _card1Area;
    _card1K = card1IsUpsetting ? _card1Area / a0 : a0 / _card1Area;

    _recalculateCard2();
  }

  void _recalculateCard2() {
    if (!hasBaseValues) return;

    final v = volume;
    final targetA2 = card2IsUpsetting
        ? _card1Area * _targetK
        : _card1Area / _targetK;
    final targetSide2 = _areaToSide(targetA2, _card2IsSquare);
    final clampedSide2 = targetSide2.clamp(
      _minSideOrDiameter,
      _maxSideOrDiameter,
    );
    _card2Area = _sideToArea(clampedSide2, _card2IsSquare);
    _card2Length = v / _card2Area;
    _card2K = card2IsUpsetting
        ? _card2Area / _card1Area
        : _card1Area / _card2Area;
  }

  void _clampCardsToBounds() {
    if (!hasBaseValues) return;
    final v = volume;
    final a0 = baseArea;

    var side1 = _areaToSide(_card1Area, _card1IsSquare);
    side1 = side1.clamp(_minSideOrDiameter, _maxSideOrDiameter);
    _card1Area = _sideToArea(side1, _card1IsSquare);
    _card1Length = v / _card1Area;
    _card1K = card1IsUpsetting ? _card1Area / a0 : a0 / _card1Area;

    var side2 = _areaToSide(_card2Area, _card2IsSquare);
    side2 = side2.clamp(_minSideOrDiameter, _maxSideOrDiameter);
    _card2Area = _sideToArea(side2, _card2IsSquare);
    _card2Length = v / _card2Area;
    _card2K = card2IsUpsetting
        ? _card2Area / _card1Area
        : _card1Area / _card2Area;
  }

  // ==================== Card Slider Setters ====================

  void setCard1SideOrDiameter(double sideOrDiam) {
    if (!hasBaseValues) return;
    final clamped = sideOrDiam.clamp(_minSideOrDiameter, _maxSideOrDiameter);
    final a = _sideToArea(clamped, _card1IsSquare);
    _card1Area = a;
    _card1Length = volume / a;
    _card1K = card1IsUpsetting ? a / baseArea : baseArea / a;
    _recalculateCard2();
    notifyListeners();
  }

  void setCard2SideOrDiameter(double sideOrDiam) {
    if (!hasBaseValues) return;
    final clamped = sideOrDiam.clamp(_minSideOrDiameter, _maxSideOrDiameter);
    final a = _sideToArea(clamped, _card2IsSquare);
    _card2Area = a;
    _card2Length = volume / a;
    _card2K = card2IsUpsetting ? a / _card1Area : _card1Area / a;
    notifyListeners();
  }

  void setCard1Length(double len) {
    if (!hasBaseValues || len <= 0) return;
    final v = volume;
    var a = v / len;
    var side = _areaToSide(a, _card1IsSquare);
    side = side.clamp(_minSideOrDiameter, _maxSideOrDiameter);
    a = _sideToArea(side, _card1IsSquare);
    _card1Area = a;
    _card1Length = v / a;
    _card1K = card1IsUpsetting ? a / baseArea : baseArea / a;
    _recalculateCard2();
    notifyListeners();
  }

  void setCard2Length(double len) {
    if (!hasBaseValues || len <= 0) return;
    final v = volume;
    var a = v / len;
    var side = _areaToSide(a, _card2IsSquare);
    side = side.clamp(_minSideOrDiameter, _maxSideOrDiameter);
    a = _sideToArea(side, _card2IsSquare);
    _card2Area = a;
    _card2Length = v / a;
    _card2K = card2IsUpsetting ? a / _card1Area : _card1Area / a;
    notifyListeners();
  }
}
