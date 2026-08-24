import 'dart:math' as math;
import 'dart:ui' show Color;
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

enum ShapeType { square, round }

enum ParamType { weight, side, length }

enum WeightUnit { kg, g }

/// 主题模式：浅色 / 深色 / 跟随系统。
enum ThemeModeSetting { light, dark, system }

/// 主题色选项。
class ThemeColorOption {
  const ThemeColorOption(this.name, this.seed);

  final String name;
  final Color seed;
}

/// 可选主题色（浅色与深色模式共用同一色种）。
/// 各色均为降低饱和度后的柔和版本，避免界面颜色过艳。
const List<ThemeColorOption> kThemeColorOptions = [
  ThemeColorOption('蓝色', Color(0xFF6A92C0)),
  ThemeColorOption('靛蓝', Color(0xFF5D6493)),
  ThemeColorOption('青色', Color(0xFF346962)),
  ThemeColorOption('绿色', Color(0xFF567D57)),
  ThemeColorOption('橙色', Color(0xFFEFAE78)),
  ThemeColorOption('红色', Color(0xFFC67777)),
  ThemeColorOption('紫色', Color(0xFF825A9A)),
  ThemeColorOption('蓝灰', Color(0xFF434B4F)),
];

/// 镦拔序列中的一张计算卡片。
class ForgingSequenceStep {
  ForgingSequenceStep({
    required this.isSquare,
    required this.area,
    required this.length,
  }) : id = _nextId++;

  static int _nextId = 0;

  /// 稳定标识，用于界面删除动画的 Key。
  final int id;
  bool isSquare;
  double area;
  double length;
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

  // === Sequence ===
  final List<ForgingSequenceStep> _seqSteps = [];

  // === Settings ===
  ThemeModeSetting _themeModeSetting = ThemeModeSetting.system;
  String _themeColorName = kThemeColorOptions.first.name;
  int _sliderStep = 5;
  int _displayRounding = 1;
  double _density = 4.51;
  String _alloyGradeName = kDefaultAlloyGrades.first.name;
  List<AlloyGrade> _alloyGrades = List.of(kDefaultAlloyGrades);
  WeightUnit _weightUnit = WeightUnit.kg;
  bool _settingsLoaded = false;

  // ==================== Getters ====================

  double get weight => _weight;
  double get sideOrDiameter => _sideOrDiameter;
  double get length => _length;
  ShapeType get shapeType => _shapeType;
  bool get isSquare => _shapeType == ShapeType.square;
  List<ParamType> get modOrder => List.unmodifiable(_modOrder);
  List<ForgingSequenceStep> get sequenceSteps => List.unmodifiable(_seqSteps);
  int get sequenceStepCount => _seqSteps.length;

  int get sliderStep => _sliderStep;
  int get displayRounding => _displayRounding;
  double get density => _density;
  ThemeModeSetting get themeModeSetting => _themeModeSetting;
  String get themeColorName => _themeColorName;
  ThemeColorOption get themeColorOption => kThemeColorOptions.firstWhere(
    (o) => o.name == _themeColorName,
    orElse: () => kThemeColorOptions.first,
  );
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

  // 顶部毛坯输入框显示原始值：用户可任意输入整数，不做取整
  double displayWeight() => _weight;
  double displaySideOrDiameter() => _sideOrDiameter;
  double displayLength() => _length;

  /// 按当前重量单位显示理论重量（g 或 kg）。
  double displayWeightForUnit() =>
      _weightUnit == WeightUnit.g ? _weight * 1000 : _weight;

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
      final types = [for (final s in orderStr) _paramTypeFromName(s)];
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

    _sliderStep = prefs.getInt('sliderStep') ?? 5;
    _displayRounding = prefs.getInt('displayRounding') ?? 1;
    _density = prefs.getDouble('density') ?? 4.51;

    _themeModeSetting = switch (prefs.getString('themeMode')) {
      'light' => ThemeModeSetting.light,
      'dark' => ThemeModeSetting.dark,
      _ => ThemeModeSetting.system,
    };
    final savedThemeColor = prefs.getString('themeColor');
    _themeColorName =
        savedThemeColor != null &&
            kThemeColorOptions.any((o) => o.name == savedThemeColor)
        ? savedThemeColor
        : kThemeColorOptions.first.name;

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

    _weightUnit = prefs.getString('weightUnit') == 'g'
        ? WeightUnit.g
        : WeightUnit.kg;

    _recalculatePassive();
    _loadSequenceSteps(prefs);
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
    _saveSetting('modOrder', [for (final t in _modOrder) _paramTypeName(t)]);
  }

  // ==================== Settings Setters ====================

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

  void setThemeModeSetting(ThemeModeSetting mode) {
    if (_themeModeSetting == mode) return;
    _themeModeSetting = mode;
    _saveSetting('themeMode', switch (mode) {
      ThemeModeSetting.light => 'light',
      ThemeModeSetting.dark => 'dark',
      ThemeModeSetting.system => 'system',
    });
    notifyListeners();
  }

  void setThemeColor(String name) {
    if (_themeColorName == name) return;
    if (!kThemeColorOptions.any((o) => o.name == name)) return;
    _themeColorName = name;
    _saveSetting('themeColor', name);
    notifyListeners();
  }

  void setDensity(double v) {
    if (v <= 0) return;
    final oldBaseArea = baseArea;
    _density = v;
    _alloyGradeName = '自定义';
    _saveSetting('density', v);
    _saveSetting('alloyGrade', _alloyGradeName);
    _recalculatePassive();
    _syncSequenceToBase(oldBaseArea);
    notifyListeners();
  }

  // ==================== Alloy Grades ====================

  void setAlloyGrade(AlloyGrade grade) {
    if (_alloyGradeName == grade.name) return;
    final oldBaseArea = baseArea;
    _alloyGradeName = grade.name;
    _density = grade.density;
    _saveSetting('alloyGrade', grade.name);
    _saveSetting('density', grade.density);
    _recalculatePassive();
    _syncSequenceToBase(oldBaseArea);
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
      final oldBaseArea = baseArea;
      _alloyGradeName = trimmed;
      _density = density;
      _saveSetting('alloyGrade', trimmed);
      _saveSetting('density', density);
      _recalculatePassive();
      _syncSequenceToBase(oldBaseArea);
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
    _weightUnit = _weightUnit == WeightUnit.kg ? WeightUnit.g : WeightUnit.kg;
    _saveSetting('weightUnit', _weightUnit == WeightUnit.g ? 'g' : 'kg');
    notifyListeners();
  }

  // ==================== Base Parameter Setters ====================

  void setWeight(double w) {
    if (w < 0) return;
    final oldBaseArea = baseArea;
    _weight = w;
    _bumpModOrder(ParamType.weight);
    _recalculatePassive();
    _syncSequenceToBase(oldBaseArea);
    notifyListeners();
  }

  void setSideOrDiameter(double v) {
    if (v < 0) return;
    final oldBaseArea = baseArea;
    _sideOrDiameter = v;
    _bumpModOrder(ParamType.side);
    _recalculatePassive();
    _syncSequenceToBase(oldBaseArea);
    notifyListeners();
  }

  void setLength(double l) {
    if (l < 0) return;
    final oldBaseArea = baseArea;
    _length = l;
    _bumpModOrder(ParamType.length);
    _recalculatePassive();
    _syncSequenceToBase(oldBaseArea);
    notifyListeners();
  }

  void setShapeType(ShapeType type) {
    if (_shapeType == type) return;
    final oldBaseArea = baseArea;
    _shapeType = type;
    _recalculatePassive();
    _syncSequenceToBase(oldBaseArea);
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
    if (index < 0 || index >= _seqSteps.length) return isSquare;
    return _seqSteps[index].isSquare;
  }

  double sequenceStepSide(int index) {
    if (index < 0 || index >= _seqSteps.length) return 0;
    return _roundForDisplay(
      _areaToSide(_seqSteps[index].area, sequenceStepIsSquare(index)),
    );
  }

  /// 卡片长度按取整规则显示。
  double sequenceStepLength(int index) {
    if (index < 0 || index >= _seqSteps.length) return 0;
    return _roundForDisplay(_seqSteps[index].length);
  }

  /// 该步变形量：截面积增减量 / 原截面积（原截面积 = 上一步，第一张为毛坯）。
  /// 返回 (原截面积 - 当前截面积) / 原截面积，拔长为正、镦粗为负。
  double sequenceStepDeformation(int index) {
    if (index < 0 || index >= _seqSteps.length) return 0;
    final cur = _seqSteps[index].area;
    final prev = index == 0 ? baseArea : _seqSteps[index - 1].area;
    if (cur <= 0 || prev <= 0) return 0;
    return (prev - cur) / prev;
  }

  /// 镦/拔自动判断：截面积变大 = 镦，变小 = 拔，完全相同 = “-”。
  String sequenceStepLabel(int index) {
    if (index < 0 || index >= _seqSteps.length) return '-';
    final cur = _seqSteps[index].area;
    final prev = index == 0 ? baseArea : _seqSteps[index - 1].area;
    final diff = cur - prev;
    if (diff > 1e-9) return '镦';
    if (diff < -1e-9) return '拔';
    return '-';
  }

  /// 新增一张卡片，默认复制上一张（第一张复制毛坯），变形量为 0、显示“-”。
  void addSequenceStep() {
    if (!hasBaseValues) return;
    final last = _seqSteps.isEmpty ? null : _seqSteps.last;
    final prevArea = last?.area ?? baseArea;
    final prevSquare = last?.isSquare ?? isSquare;
    _seqSteps.add(
      ForgingSequenceStep(
        isSquare: prevSquare,
        area: prevArea,
        length: volume / prevArea,
      ),
    );
    _saveSeqSteps();
    notifyListeners();
  }

  void removeSequenceStep(int index) {
    if (index < 0 || index >= _seqSteps.length) return;
    _seqSteps.removeAt(index);
    _saveSeqSteps();
    notifyListeners();
  }

  void setSequenceStepShape(int index, ShapeType type) {
    if (index < 0 || index >= _seqSteps.length) return;
    _seqSteps[index].isSquare = type == ShapeType.square;
    _saveSeqSteps();
    notifyListeners();
  }

  void setSequenceStepSide(int index, double sideOrDiam) {
    if (!hasBaseValues || index < 0 || index >= _seqSteps.length) return;
    if (!sideOrDiam.isFinite || sideOrDiam <= 0) return;
    final rounded = _roundForDisplay(sideOrDiam);
    if (rounded <= 0) return;
    final oldAreas = [for (final s in _seqSteps) s.area];
    final step = _seqSteps[index];
    step.area = _sideToArea(rounded, step.isSquare);
    step.length = volume / step.area;
    _applyPropagation(oldAreas, index);
    _saveSeqSteps();
    notifyListeners();
  }

  void setSequenceStepLength(int index, double len) {
    if (!hasBaseValues || index < 0 || index >= _seqSteps.length) return;
    if (!len.isFinite || len <= 0) return;
    final rounded = _roundForDisplay(len);
    if (rounded <= 0) return;
    final oldAreas = [for (final s in _seqSteps) s.area];
    final step = _seqSteps[index];
    step.area = volume / rounded;
    step.length = rounded;
    _applyPropagation(oldAreas, index);
    _saveSeqSteps();
    notifyListeners();
  }

  /// 编辑某张卡后，从它往后按各段原有面积比例级联重算。
  void _applyPropagation(List<double> oldAreas, int index) {
    for (var j = index + 1; j < _seqSteps.length; j++) {
      _seqSteps[j].area =
          _seqSteps[j - 1].area * (oldAreas[j] / oldAreas[j - 1]);
      _seqSteps[j].length = volume / _seqSteps[j].area;
    }
  }

  /// 毛坯参数变化后保持各段面积比例重新串联。
  void _syncSequenceToBase(double oldBaseArea) {
    if (_seqSteps.isEmpty) return;
    final v = volume;
    if (v <= 0) return;
    final oldAreas = [for (final s in _seqSteps) s.area];
    if (oldBaseArea > 0 && baseArea > 0) {
      _seqSteps[0].area = baseArea * (oldAreas[0] / oldBaseArea);
    }
    _seqSteps[0].length = v / _seqSteps[0].area;
    _applyPropagation(oldAreas, 0);
  }

  void _saveSeqSteps() {
    _saveSetting('seqStepShapes', [
      for (final s in _seqSteps) s.isSquare ? 'square' : 'round',
    ]);
    _saveSetting('seqStepAreas', [
      for (final s in _seqSteps) s.area.toString(),
    ]);
  }

  void _loadSequenceSteps(SharedPreferences prefs) {
    _seqSteps.clear();
    final shapes = prefs.getStringList('seqStepShapes') ?? const [];
    final areas = prefs.getStringList('seqStepAreas') ?? const [];
    if (shapes.isEmpty || shapes.length != areas.length) return;
    final v = volume;
    if (v <= 0) return;
    for (var i = 0; i < shapes.length; i++) {
      final a = double.tryParse(areas[i]);
      if (a == null || !a.isFinite || a <= 0) continue;
      _seqSteps.add(
        ForgingSequenceStep(
          isSquare: shapes[i] != 'round',
          area: a,
          length: v / a,
        ),
      );
    }
  }
}
