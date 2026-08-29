import 'dart:math' as math;
import 'package:flutter/foundation.dart';
import 'app_settings.dart';
import 'base_params.dart';
import 'calculation_scheme.dart';
import 'forge_types.dart';
import 'sequence.dart';
import 'settings_storage.dart';

export 'forge_types.dart';

/// 全局状态协调器：组合 [BaseParams]、[SequenceController]、[AppSettings]，
/// 负责跨模块联动（被动重算、序列级联）、持久化调度与撤销/重做。
///
/// 撤销/重做覆盖会改变计算结果的修改：毛坯参数、形状、密度/牌号、
/// 牌号列表以及序列卡片。纯展示类设置（主题、取整、步长、单位）不入栈。
class ForgingProvider extends ChangeNotifier {
  final BaseParams base = BaseParams();
  late final SequenceController seq = SequenceController(base);
  final AppSettings settings = AppSettings();
  final SettingsStorage storage = SettingsStorage();

  // ==================== 计算方案 ====================

  List<CalculationScheme> _schemes = [];
  String? _currentSchemeName;

  List<CalculationScheme> get schemes => List.unmodifiable(_schemes);
  String? get currentSchemeName => _currentSchemeName;
  bool get hasCurrentScheme => _currentSchemeName != null;

  // ==================== Undo / Redo ====================

  final List<_StateSnapshot> _undoStack = [];
  final List<_StateSnapshot> _redoStack = [];
  DateTime _lastEdit = DateTime.fromMillisecondsSinceEpoch(0);
  String? _lastMutationKey;
  static const int _maxUndoDepth = 50;
  static const Duration _coalesceWindow = Duration(milliseconds: 800);

  bool get canUndo => _undoStack.isNotEmpty;
  bool get canRedo => _redoStack.isNotEmpty;

  void undo() {
    if (_undoStack.isEmpty) return;
    _redoStack.add(_capture());
    _apply(_undoStack.removeLast());
    _persistAll();
    _syncCurrentScheme();
    notifyListeners();
  }

  void redo() {
    if (_redoStack.isEmpty) return;
    _undoStack.add(_capture());
    _apply(_redoStack.removeLast());
    _persistAll();
    _syncCurrentScheme();
    notifyListeners();
  }

  /// 记录一步可撤销状态。
  ///
  /// [key] 标识修改来源：同一来源的连续修改（如长按拖动）在窗口内
  /// 合并为一个撤销步骤，不同来源的快速操作各自成步。
  void _pushUndo(String key) {
    final now = DateTime.now();
    final snapshot = _capture();
    if (_undoStack.isNotEmpty &&
        key == _lastMutationKey &&
        now.difference(_lastEdit) <= _coalesceWindow) {
      _undoStack[_undoStack.length - 1] = snapshot;
    } else {
      _undoStack.add(snapshot);
      if (_undoStack.length > _maxUndoDepth) _undoStack.removeAt(0);
    }
    _redoStack.clear();
    _lastEdit = now;
    _lastMutationKey = key;
  }

  _StateSnapshot _capture() => _StateSnapshot(
    weight: base.weight,
    side: base.sideOrDiameter,
    length: base.length,
    shape: base.shapeType,
    modOrder: List.of(base.modOrder),
    density: settings.density,
    gradeName: settings.alloyGradeName,
    alloyGrades: List.of(settings.alloyGrades),
    steps: [for (final s in seq.steps) (s.isSquare, s.area)],
    currentSchemeName: _currentSchemeName,
  );

  void _apply(_StateSnapshot s) {
    base
      ..weight = s.weight
      ..sideOrDiameter = s.side
      ..length = s.length
      ..shapeType = s.shape;
    base.modOrder
      ..clear()
      ..addAll(s.modOrder);
    settings
      ..density = s.density
      ..alloyGradeName = s.gradeName
      ..alloyGrades = List.of(s.alloyGrades);
    seq.replaceAll(s.steps);
    _currentSchemeName = s.currentSchemeName;
  }

  void _clearHistory() {
    _undoStack.clear();
    _redoStack.clear();
    _lastEdit = DateTime.fromMillisecondsSinceEpoch(0);
    _lastMutationKey = null;
  }

  // ==================== Getters ====================

  double get weight => base.weight;
  double get sideOrDiameter => base.sideOrDiameter;
  double get length => base.length;
  ShapeType get shapeType => base.shapeType;
  bool get isSquare => base.isSquare;
  List<ParamType> get modOrder => List.unmodifiable(base.modOrder);
  List<ForgingSequenceStep> get sequenceSteps => seq.steps;
  int get sequenceStepCount => seq.count;

  int get sliderStep => settings.sliderStep;
  int get displayRounding => settings.displayRounding;
  DeformationMode get deformationMode => settings.deformationMode;
  AspectRatioMode get aspectRatioMode => settings.aspectRatioMode;
  double get density => settings.density;
  ThemeModeSetting get themeModeSetting => settings.themeMode;
  String get themeColorName => settings.themeColorName;
  ThemeColorOption get themeColorOption => settings.themeColorOption;
  String get alloyGradeName => settings.alloyGradeName;
  bool get isCustomGrade => settings.isCustomGrade;
  List<AlloyGrade> get alloyGrades => List.unmodifiable(settings.alloyGrades);
  WeightUnit get weightUnit => settings.weightUnit;
  String get weightUnitLabel => settings.weightUnitLabel;
  bool get settingsLoaded => settings.loaded;

  // === Computed ===

  double get baseArea => base.baseArea;
  double get volume => base.volume;
  bool get hasBaseValues => base.hasBaseValues;

  bool isParamActive(ParamType type) => base.isParamActive(type);

  /// 按当前重量单位显示理论重量（g 或 kg）。
  double displayWeightForUnit() =>
      settings.weightUnit == WeightUnit.g ? base.weight * 1000 : base.weight;

  /// 把按当前单位输入的值转换为内部使用的 kg。
  double weightInputToKg(double v) =>
      settings.weightUnit == WeightUnit.g ? v / 1000 : v;

  // ==================== 加载 ====================

  Future<void> loadSettings() async {
    final data = await storage.load();
    final modOrder = data.modOrder;
    if (modOrder != null) {
      base.modOrder
        ..clear()
        ..addAll(modOrder);
    }
    base.weight = data.weight;
    base.sideOrDiameter = data.sideOrDiameter;
    base.length = data.length;
    base.shapeType = data.shapeType;
    settings
      ..sliderStep = data.sliderStep
      ..displayRounding = data.displayRounding
      ..deformationMode = data.deformationMode
      ..aspectRatioMode = data.aspectRatioMode
      ..themeMode = data.themeMode
      ..themeColorName = data.themeColorName
      ..alloyGrades = List.of(data.alloyGrades)
      ..alloyGradeName = data.alloyGradeName
      ..density = data.density
      ..weightUnit = data.weightUnit;

    base.recalculatePassive(settings.density);
    seq.replaceAll(base.volume > 0 ? data.seqSteps : const []);
    settings.loaded = true;
    _schemes = List.of(data.schemes);
    _currentSchemeName = null;
    _clearHistory();
    notifyListeners();
  }

  // ==================== 设置项（不入撤销栈） ====================

  void setSliderStep(int v) {
    settings.sliderStep = v;
    storage.saveSettings(settings);
    notifyListeners();
  }

  void setDisplayRounding(int v) {
    settings.displayRounding = v;
    storage.saveSettings(settings);
    notifyListeners();
  }

  void setDeformationMode(DeformationMode mode) {
    if (settings.deformationMode == mode) return;
    settings.deformationMode = mode;
    storage.saveSettings(settings);
    notifyListeners();
  }

  void setAspectRatioMode(AspectRatioMode mode) {
    if (settings.aspectRatioMode == mode) return;
    settings.aspectRatioMode = mode;
    storage.saveSettings(settings);
    notifyListeners();
  }

  void setThemeModeSetting(ThemeModeSetting mode) {
    if (settings.themeMode == mode) return;
    settings.themeMode = mode;
    storage.saveSettings(settings);
    notifyListeners();
  }

  void setThemeColor(String name) {
    if (settings.themeColorName == name) return;
    if (!kThemeColorOptions.any((o) => o.name == name)) return;
    settings.themeColorName = name;
    storage.saveSettings(settings);
    notifyListeners();
  }

  void toggleWeightUnit() {
    settings.toggleWeightUnit();
    storage.saveSettings(settings);
    notifyListeners();
  }

  // ==================== 毛坯参数 ====================

  void setWeight(double w) => _setBaseParam(ParamType.weight, w);

  void setSideOrDiameter(double v) => _setBaseParam(ParamType.side, v);

  void setLength(double l) => _setBaseParam(ParamType.length, l);

  /// 修改毛坯参数后统一：提升 LIFO 优先级、重算被动参数、级联序列。
  void _setBaseParam(ParamType type, double v) {
    if (v < 0) return;
    _mutateCalc('base:${type.name}', () {
      final oldArea = base.baseArea;
      base.set(type, v);
      base.recalculatePassive(settings.density);
      seq.syncToBase(oldArea);
    });
  }

  void setShapeType(ShapeType type) {
    if (base.shapeType == type) return;
    _mutateCalc('base:shape', () {
      final oldArea = base.baseArea;
      base.shapeType = type;
      base.recalculatePassive(settings.density);
      seq.syncToBase(oldArea);
    });
  }

  // ==================== 密度与牌号 ====================

  void setDensity(double v) {
    if (v <= 0) return;
    _mutateCalc('density', () {
      final oldArea = base.baseArea;
      settings.applyDensity('自定义', v);
      base.recalculatePassive(settings.density);
      seq.syncToBase(oldArea);
    });
  }

  void setAlloyGrade(AlloyGrade grade) {
    if (settings.alloyGradeName == grade.name) return;
    _mutateCalc('density', () {
      final oldArea = base.baseArea;
      settings.applyDensity(grade.name, grade.density);
      base.recalculatePassive(settings.density);
      seq.syncToBase(oldArea);
    });
  }

  void addAlloyGrade(String name, double density) {
    _mutateCalc('grades', () => settings.addGrade(name, density));
  }

  void updateAlloyGrade(String oldName, String newName, double density) {
    _mutateCalc('grades', () {
      final oldArea = base.baseArea;
      final affectsSelected = settings.updateGrade(oldName, newName, density);
      if (affectsSelected) {
        base.recalculatePassive(settings.density);
        seq.syncToBase(oldArea);
      }
    });
  }

  void removeAlloyGrade(String name) {
    _mutateCalc('grades', () => settings.removeGrade(name));
  }

  // ==================== 序列卡片 ====================

  bool sequenceStepIsSquare(int index) => seq.stepIsSquare(index);

  double sequenceStepSide(int index) =>
      seq.stepSide(index, settings.displayRounding);

  double sequenceStepLength(int index) =>
      seq.stepLength(index, settings.displayRounding);

  double sequenceStepDeformation(int index) =>
      seq.stepDeformation(index, settings.deformationMode);

  String sequenceStepLabel(int index) => seq.stepLabel(index);

  /// 该步变形后的高径比：长度 / 参考直径（方坯分母见设置）。
  double sequenceStepAspectRatio(int index) =>
      seq.stepAspectRatio(index, settings.aspectRatioMode);

  void addSequenceStep() {
    if (!base.hasBaseValues) return;
    _mutateSeq('seq:add', () => seq.add());
  }

  void removeSequenceStep(int index) {
    if (index < 0 || index >= seq.count) return;
    _mutateSeq('seq:remove', () => seq.remove(index));
  }

  void setSequenceStepShape(int index, ShapeType type) {
    if (index < 0 || index >= seq.count) return;
    _mutateSeq('seq:$index:shape', () => seq.setShape(index, type));
  }

  void setSequenceStepSide(int index, double v) {
    if (!base.hasBaseValues || index < 0 || index >= seq.count) return;
    if (!v.isFinite || v <= 0) return;
    if (SequenceController.roundValue(v, settings.displayRounding) <= 0) return;
    _mutateSeq('seq:$index:side', () => seq.setSide(index, v, settings.displayRounding));
  }

  void setSequenceStepLength(int index, double len) {
    if (!base.hasBaseValues || index < 0 || index >= seq.count) return;
    if (!len.isFinite || len <= 0) return;
    if (SequenceController.roundValue(len, settings.displayRounding) <= 0) {
      return;
    }
    _mutateSeq(
      'seq:$index:length',
      () => seq.setLength(index, len, settings.displayRounding),
    );
  }

  // ==================== 变更封装 ====================

  /// 计算类变更：入撤销栈 → 执行 → 持久化全部相关数据 → 实时写回当前方案 → 通知。
  void _mutateCalc(String key, void Function() fn) {
    _pushUndo(key);
    fn();
    _persistAll();
    _syncCurrentScheme();
    notifyListeners();
  }

  /// 仅序列卡片变更。
  void _mutateSeq(String key, void Function() fn) {
    _pushUndo(key);
    fn();
    storage.saveSeqSteps(seq);
    _syncCurrentScheme();
    notifyListeners();
  }

  void _persistAll() {
    storage.saveBase(base);
    storage.saveSettings(settings);
    storage.saveSeqSteps(seq);
  }

  // ==================== 计算方案 ====================

  /// 编辑实时写回：当前方案存在时，把当前计算状态同步进方案列表并落盘。
  void _syncCurrentScheme() {
    final name = _currentSchemeName;
    if (name == null) return;
    final idx = _schemes.indexWhere((s) => s.name == name);
    if (idx < 0) return;
    _schemes[idx] = _schemeFromCurrent(name);
    storage.saveSchemes(_schemes);
  }

  CalculationScheme _schemeFromCurrent(String name) => CalculationScheme(
    name: name,
    weight: base.weight,
    sideOrDiameter: base.sideOrDiameter,
    length: base.length,
    shapeType: base.shapeType,
    modOrder: List.of(base.modOrder),
    steps: [for (final s in seq.steps) (s.isSquare, s.area)],
    gradeName: settings.alloyGradeName,
    density: settings.density,
  );

  /// 下一个自动递增名："方案 N"（取现有编号最大值 + 1）。
  String _nextSchemeName() {
    var maxN = 0;
    for (final s in _schemes) {
      final m = RegExp(r'^方案 (\d+)$').firstMatch(s.name);
      if (m != null) maxN = math.max(maxN, int.parse(m.group(1)!));
    }
    return '方案 ${maxN + 1}';
  }

  /// 载入方案：恢复毛坯/序列/牌号，成为当前方案（可撤销）。
  void loadScheme(String name) {
    final scheme = _schemes.where((s) => s.name == name).firstOrNull;
    if (scheme == null) return;
    _mutateCalc('scheme:load', () {
      base.weight = scheme.weight;
      base.sideOrDiameter = scheme.sideOrDiameter;
      base.length = scheme.length;
      base.shapeType = scheme.shapeType;
      base.modOrder
        ..clear()
        ..addAll(scheme.modOrder);
      // 牌号不存在时回退"自定义"，密度用方案内保存值
      final grade = settings.alloyGrades
          .where((g) => g.name == scheme.gradeName)
          .firstOrNull;
      settings.applyDensity(grade?.name ?? '自定义', scheme.density);
      seq.replaceAll(base.volume > 0 ? scheme.steps : const []);
      _currentSchemeName = name;
    });
  }

  /// 把当前计算内容保存为一个新方案（自动命名，成为当前方案）。
  void saveCurrentAsNewScheme() {
    final name = _nextSchemeName();
    _mutateCalc('scheme:create', () {
      _schemes.add(_schemeFromCurrent(name));
      _currentSchemeName = name;
    });
  }

  /// 新建空白方案并切换过去（清空工作区，之后编辑实时写回该方案）。
  void createBlankScheme() {
    final name = _nextSchemeName();
    _mutateCalc('scheme:create', () {
      base.weight = 0;
      base.sideOrDiameter = 0;
      base.length = 0;
      base.shapeType = ShapeType.square;
      base.modOrder
        ..clear()
        ..addAll([ParamType.side, ParamType.length, ParamType.weight]);
      settings.applyDensity(
        kDefaultAlloyGrades.first.name,
        kDefaultAlloyGrades.first.density,
      );
      seq.replaceAll(const []);
      _schemes.add(
        CalculationScheme(
          name: name,
          weight: 0,
          sideOrDiameter: 0,
          length: 0,
          shapeType: ShapeType.square,
          modOrder: const [ParamType.side, ParamType.length, ParamType.weight],
          steps: const [],
          gradeName: kDefaultAlloyGrades.first.name,
          density: kDefaultAlloyGrades.first.density,
        ),
      );
      _currentSchemeName = name;
    });
  }

  /// 重命名方案（重名或空名忽略；当前方案同步改名）。
  void renameScheme(String oldName, String newName) {
    final trimmed = newName.trim();
    if (trimmed.isEmpty || trimmed == oldName) return;
    if (_schemes.any((s) => s.name == trimmed)) return;
    final idx = _schemes.indexWhere((s) => s.name == oldName);
    if (idx < 0) return;
    _schemes[idx] = _schemes[idx].renamed(trimmed);
    if (_currentSchemeName == oldName) _currentSchemeName = trimmed;
    storage.saveSchemes(_schemes);
    notifyListeners();
  }

  /// 删除方案（当前方案被删则取消当前标记）。
  void deleteScheme(String name) {
    final idx = _schemes.indexWhere((s) => s.name == name);
    if (idx < 0) return;
    _schemes.removeAt(idx);
    if (_currentSchemeName == name) _currentSchemeName = null;
    storage.saveSchemes(_schemes);
    notifyListeners();
  }

  /// 复制方案为新方案（长按"另存为"，自动命名，不影响当前方案）。
  void duplicateScheme(String name) {
    final idx = _schemes.indexWhere((s) => s.name == name);
    if (idx < 0) return;
    _schemes.add(_schemes[idx].renamed(_nextSchemeName()));
    storage.saveSchemes(_schemes);
    notifyListeners();
  }
}

/// 撤销/重做用状态快照。
class _StateSnapshot {
  const _StateSnapshot({
    required this.weight,
    required this.side,
    required this.length,
    required this.shape,
    required this.modOrder,
    required this.density,
    required this.gradeName,
    required this.alloyGrades,
    required this.steps,
    required this.currentSchemeName,
  });

  final double weight;
  final double side;
  final double length;
  final ShapeType shape;
  final List<ParamType> modOrder;
  final double density;
  final String gradeName;
  final List<AlloyGrade> alloyGrades;
  final List<(bool, double)> steps;
  final String? currentSchemeName;
}
