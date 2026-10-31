import 'dart:math' as math;
import 'package:flutter/foundation.dart';
import 'package:flutter/painting.dart' show Color;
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

  /// 计算页头部展示的方案名；没有当前方案或名称为空时显示“未命名方案”。
  String get currentSchemeLabel {
    final name = _currentSchemeName?.trim();
    return (name == null || name.isEmpty) ? '未命名方案' : name;
  }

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
  /// [before] 为修改前的状态；未传入时即时捕获。
  void _pushUndo(String key, [_StateSnapshot? before]) {
    final now = DateTime.now();
    final snapshot = before ?? _capture();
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
    steps: seq.snapshot(),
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
  List<SequenceStep> get sequenceSteps => seq.steps;
  int get sequenceStepCount => seq.count;

  int get sliderStep => settings.sliderStep;
  double get displayPrecision => settings.displayPrecision;

  /// 显示小数位（精度小于 1 时为 1，否则 0）。
  int get displayDecimals => settings.displayDecimals;
  DeformationMode get deformationMode => settings.deformationMode;
  AspectRatioMode get aspectRatioMode => settings.aspectRatioMode;
  double get density => settings.density;
  ThemeModeSetting get themeModeSetting => settings.themeMode;
  String get themeColorName => settings.themeColorName;
  ThemeColorOption get themeColorOption => settings.themeColorOption;
  List<ThemeColorOption> get themeColorOptions =>
      List.unmodifiable(settings.themeColorOptions);

  /// 下一个可用的自定义颜色默认名（自定义1、自定义2…）。
  String get nextThemeColorName {
    var i = 1;
    while (settings.themeColorOptions.any((o) => o.name == '自定义$i')) {
      i++;
    }
    return '自定义$i';
  }
  String get alloyGradeName => settings.alloyGradeName;
  bool get isCustomGrade => settings.isCustomGrade;
  List<AlloyGrade> get alloyGrades => List.unmodifiable(settings.alloyGrades);
  WeightUnit get weightUnit => settings.weightUnit;
  WeightDisplayMode get weightDisplayMode => settings.weightDisplayMode;
  String get weightUnitLabel => settings.weightUnitLabel;
  bool get animationsEnabled => settings.animationsEnabled;
  bool get hapticsEnabled => settings.hapticsEnabled;
  bool get settingsLoaded => settings.loaded;

  // === Computed ===

  double get baseArea => base.baseArea;
  double get volume => base.volume;
  bool get hasBaseValues => base.hasBaseValues;

  bool isParamActive(ParamType type) => base.isParamActive(type);

  bool isParamLatest(ParamType type) => base.isParamLatest(type);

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
      ..displayPrecision = data.displayPrecision
      ..deformationMode = data.deformationMode
      ..aspectRatioMode = data.aspectRatioMode
      ..themeMode = data.themeMode
      ..themeColorName = data.themeColorName
      ..themeColorOptions = List.of(data.themeColorOptions)
      ..alloyGrades = List.of(data.alloyGrades)
      ..alloyGradeName = data.alloyGradeName
      ..density = data.density
      ..weightUnit = data.weightUnit
      ..weightDisplayMode = data.weightDisplayMode
      ..animationsEnabled = data.animationsEnabled
      ..hapticsEnabled = data.hapticsEnabled;

    base.recalculatePassive(settings.density);
    seq.replaceAll(base.volume > 0 ? data.seqSteps : const []);
    settings.loaded = true;
    _schemes = List.of(data.schemes);
    // 冷启动恢复上次的方案名；方案已被删除/改名时回退为未命名。
    final savedName = data.currentSchemeName;
    _currentSchemeName =
        (savedName != null && _schemes.any((s) => s.name == savedName))
        ? savedName
        : null;
    _clearHistory();
    notifyListeners();
  }

  // ==================== 设置项（不入撤销栈） ====================

  void setSliderStep(int v) {
    settings.sliderStep = v;
    storage.saveSettings(settings);
    notifyListeners();
  }

  void setDisplayPrecision(double v) {
    if (!v.isFinite || v <= 0) return;
    if (settings.displayPrecision == v) return;
    settings.displayPrecision = v;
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
    if (!settings.themeColorOptions.any((o) => o.name == name)) return;
    settings.themeColorName = name;
    storage.saveSettings(settings);
    notifyListeners();
  }

  /// 新增自定义主题色并立即使用；名称或颜色重复时返回 false。
  bool addThemeColor({required String name, required Color color}) {
    final trimmed = name.trim();
    if (trimmed.isEmpty) return false;
    final normalized = Color(0xFF000000 | (color.toARGB32() & 0xFFFFFF));
    if (settings.themeColorOptions.any((o) => o.name == trimmed)) {
      return false;
    }
    if (settings.themeColorOptions.any(
      (o) => o.seed.toARGB32() == normalized.toARGB32(),
    )) {
      return false;
    }
    settings.themeColorOptions.add(ThemeColorOption(trimmed, normalized));
    settings.themeColorName = trimmed;
    storage.saveSettings(settings);
    notifyListeners();
    return true;
  }

  /// 删除主题色；至少保留一个，删除当前色后自动切到第一个剩余色。
  bool removeThemeColor(String name) {
    if (settings.themeColorOptions.length <= 1) return false;
    final index = settings.themeColorOptions.indexWhere((o) => o.name == name);
    if (index < 0) return false;
    settings.themeColorOptions.removeAt(index);
    if (settings.themeColorName == name) {
      settings.themeColorName = settings.themeColorOptions.first.name;
    }
    storage.saveSettings(settings);
    notifyListeners();
    return true;
  }

  /// 只读重量的显示单位模式（自动 / kg / g）。
  void setWeightDisplayMode(WeightDisplayMode mode) {
    if (settings.weightDisplayMode == mode) return;
    settings.weightDisplayMode = mode;
    storage.saveSettings(settings);
    notifyListeners();
  }

  /// 按显示单位模式格式化只读重量（输入单位不受影响）。
  String formatDisplayWeight(double kg) {
    final useGrams = switch (settings.weightDisplayMode) {
      WeightDisplayMode.g => true,
      WeightDisplayMode.kg => false,
      WeightDisplayMode.auto => kg < 1,
    };
    return useGrams
        ? '${formatWeightText(kg * 1000)} g'
        : '${formatWeightText(kg)} kg';
  }

  void toggleWeightUnit() {
    settings.toggleWeightUnit();
    storage.saveSettings(settings);
    notifyListeners();
  }

  /// 界面动画开关（纯展示设置，不入撤销栈）。
  void setAnimationsEnabled(bool v) {
    if (settings.animationsEnabled == v) return;
    settings.animationsEnabled = v;
    storage.saveSettings(settings);
    notifyListeners();
  }

  /// 触觉反馈开关（纯展示设置，不入撤销栈）。
  void setHapticsEnabled(bool v) {
    if (settings.hapticsEnabled == v) return;
    settings.hapticsEnabled = v;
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
      final oldVolume = base.volume;
      base.set(type, v);
      base.recalculatePassive(settings.density);
      seq.syncToBase(oldBaseArea: oldArea, oldVolume: oldVolume);
    });
  }

  void setShapeType(ShapeType type) {
    if (base.shapeType == type) return;
    _mutateCalc('base:shape', () {
      final oldArea = base.baseArea;
      final oldVolume = base.volume;
      base.shapeType = type;
      base.recalculatePassive(settings.density);
      seq.syncToBase(oldBaseArea: oldArea, oldVolume: oldVolume);
    });
  }

  // ==================== 密度与牌号 ====================

  void setDensity(double v) {
    if (v <= 0) return;
    _mutateCalc('density', () {
      final oldArea = base.baseArea;
      final oldVolume = base.volume;
      settings.applyDensity('自定义', v);
      base.recalculatePassive(settings.density);
      seq.syncToBase(oldBaseArea: oldArea, oldVolume: oldVolume);
    });
  }

  void setAlloyGrade(AlloyGrade grade) {
    if (settings.alloyGradeName == grade.name) return;
    _mutateCalc('density', () {
      final oldArea = base.baseArea;
      final oldVolume = base.volume;
      settings.applyDensity(grade.name, grade.density);
      base.recalculatePassive(settings.density);
      seq.syncToBase(oldBaseArea: oldArea, oldVolume: oldVolume);
    });
  }

  void addAlloyGrade(String name, double density) {
    _mutateCalc('grades', () => settings.addGrade(name, density));
  }

  void updateAlloyGrade(String oldName, String newName, double density) {
    _mutateCalc('grades', () {
      final oldArea = base.baseArea;
      final oldVolume = base.volume;
      final affectsSelected = settings.updateGrade(oldName, newName, density);
      if (affectsSelected) {
        base.recalculatePassive(settings.density);
        seq.syncToBase(oldBaseArea: oldArea, oldVolume: oldVolume);
      }
    });
  }

  void removeAlloyGrade(String name) {
    _mutateCalc('grades', () => settings.removeGrade(name));
  }

  // ==================== 序列卡片 ====================

  /// 卡片形状。
  StepShape sequenceStepShape(int index) =>
      seq.stepAt(index)?.shape ?? StepShape.square;

  /// 是否为可计算变形量/高径比的方坯、圆坯卡片。
  bool sequenceStepIsSquareRound(int index) => seq.isSquareRound(index);

  int sequenceStepFieldCount(int index) =>
      seq.stepAt(index)?.fieldCount ?? 0;

  /// 卡片第 [field] 个尺寸的标签（边长/直径/长/宽/高/外径/内径/…）。
  String sequenceStepFieldLabel(int index, int field) {
    final step = seq.stepAt(index);
    if (step == null || field < 0 || field >= step.fieldCount) return '';
    return step.shape.fieldLabels[field];
  }

  /// 卡片第 [field] 个尺寸的显示值（按取整规则取整）。
  double sequenceStepFieldValue(int index, int field) =>
      seq.stepFieldValue(index, field, settings.displayPrecision);

  /// 卡片第 [field] 个尺寸允许的最小输入值（环/管内径可为 0）。
  double sequenceStepFieldMin(int index, int field) =>
      seq.stepAt(index)?.minForField(field) ?? 0.01;

  /// 该尺寸是否为主动尺寸（不随体积自动推导），用于界面标记。
  bool sequenceStepFieldIsActive(int index, int field) =>
      seq.stepAt(index)?.isFieldActive(field) ?? false;

  /// 变形量；本卡或上一步不是方坯/圆坯时返回 null（界面显示 "-"）。
  double? sequenceStepDeformation(int index) =>
      seq.stepDeformation(index, settings.deformationMode);

  /// 镦/拔标记；无法判断时返回 "-"。
  String sequenceStepLabel(int index) => seq.stepLabel(index);

  /// 该步变形后的高径比（仅方坯/圆坯）。
  double? sequenceStepAspectRatio(int index) =>
      seq.stepAspectRatio(index, settings.aspectRatioMode);

  /// 卡片体积（mm³）。
  double sequenceStepVolume(int index) => seq.stepAt(index)?.volume ?? 0;

  /// 卡片等效截面积（方坯/圆坯即实际截面积）。
  double sequenceStepArea(int index) => seq.stepAt(index)?.equivalentArea ?? 0;

  /// 卡片轴向长度。
  double sequenceStepAxialLength(int index) =>
      seq.stepAt(index)?.axialLength ?? 0;

  /// 成品形状卡片的派生信息：净重 + 该形状的特征值。
  ///
  /// 方坯/圆坯卡片返回空（右侧已展示变形与高径比）。
  List<StepStat> sequenceStepStats(int index) {
    final step = seq.stepAt(index);
    if (step == null) return const [];
    final precision = settings.displayPrecision;
    final characteristic = switch (step) {
      SquareRoundStep() => null,
      PlateStep p => StepStat(
        '断面',
        '${formatDimension(p.width, precision)}×'
            '${formatDimension(p.height, precision)}',
      ),
      RingStep r => StepStat(
        '壁厚',
        '${formatDimension(r.wallThickness, precision)} mm',
      ),
      SteppedStep s => StepStat(
        '总长',
        '${formatDimension(s.totalLength, precision)} mm',
      ),
    };
    if (characteristic == null) {
      // 方坯/圆坯只在作为最后一张卡时显示净重，其余情况不占卡片高度。
      if (index != seq.count - 1) return const [];
      return [StepStat('净重', formatDisplayWeight(step.volume * density * 1e-6))];
    }
    return [
      StepStat('净重', formatDisplayWeight(step.volume * density * 1e-6)),
      characteristic,
    ];
  }

  /// 截至最后一张卡的累计损耗率（0~1）。
  double get cumulativeLoss => seq.cumulativeLoss;

  /// 成品净重（最后一张卡的体积 × 密度）；无卡片时即毛坯重量。
  double get netWeightKg => seq.finalVolume * density * 1e-6;

  /// 某张卡的损耗百分比（0~50）。
  double sequenceStepLossPercent(int index) =>
      (seq.stepAt(index)?.lossRate ?? 0) * 100;

  /// 设置某张卡的损耗百分比（0~50），并重新配平本卡与下游卡片。
  StepEditResult setSequenceStepLoss(int index, double percent) {
    if (!base.hasBaseValues || index < 0 || index >= seq.count) {
      return StepEditResult.invalidValue;
    }
    if (!percent.isFinite) return StepEditResult.invalidValue;
    final before = _capture();
    final result = seq.setLossPercent(index, percent);
    if (result != StepEditResult.ok) return result;
    _commitSeq('seq:$index:loss', before);
    return result;
  }

  void addSequenceStep() {
    if (!base.hasBaseValues) return;
    _mutateSeq('seq:add', () {
      seq.add();
      return true;
    });
  }

  void removeSequenceStep(int index) {
    if (index < 0 || index >= seq.count) return;
    _mutateSeq('seq:remove', () {
      seq.remove(index);
      return true;
    });
  }

  /// 切换卡片形状（方坯/圆坯/板坯/环/台阶）。
  bool setSequenceStepShape(int index, StepShape shape) {
    if (index < 0 || index >= seq.count) return false;
    return _mutateSeq('seq:$index:shape', () => seq.setShape(index, shape));
  }

  /// 修改卡片尺寸；返回结果用于界面区分"数值非法"与"无法配平"。
  StepEditResult setSequenceStepField(int index, int field, double v) {
    if (!base.hasBaseValues || index < 0 || index >= seq.count) {
      return StepEditResult.invalidValue;
    }
    if (!v.isFinite) return StepEditResult.invalidValue;
    final before = _capture();
    final result = seq.setField(
      index,
      field,
      v,
      settings.displayPrecision,
    );
    if (result != StepEditResult.ok) return result;
    _commitSeq('seq:$index:field:$field', before);
    return result;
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

  /// 仅序列卡片变更：执行成功后才入撤销栈并落盘。
  bool _mutateSeq(String key, bool Function() fn) {
    final before = _capture();
    if (!fn()) return false;
    _commitSeq(key, before);
    return true;
  }

  /// 序列变更成功后的统一收尾：入撤销栈、落盘、写回方案、通知。
  void _commitSeq(String key, _StateSnapshot before) {
    _pushUndo(key, before);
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
    storage.saveCurrentSchemeName(_currentSchemeName);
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
    steps: seq.snapshot(),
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
    storage.saveCurrentSchemeName(_currentSchemeName);
    notifyListeners();
  }

  /// 删除方案（当前方案被删则取消当前标记）。
  void deleteScheme(String name) {
    final idx = _schemes.indexWhere((s) => s.name == name);
    if (idx < 0) return;
    _schemes.removeAt(idx);
    if (_currentSchemeName == name) _currentSchemeName = null;
    storage.saveSchemes(_schemes);
    storage.saveCurrentSchemeName(_currentSchemeName);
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
  final List<StepSnapshot> steps;
  final String? currentSchemeName;
}
