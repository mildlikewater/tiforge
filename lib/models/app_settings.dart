import 'forge_types.dart';

/// 应用设置项：主题、步长、取整、密度、牌号、重量单位。
///
/// 纯状态与校验，不负责持久化（由 SettingsStorage 处理）也不触发通知。
class AppSettings {
  ThemeModeSetting themeMode = ThemeModeSetting.system;
  String themeColorName = kThemeColorOptions.first.name;

  /// 内置色 + 用户自定义色（可增删）。
  List<ThemeColorOption> themeColorOptions = List.of(kThemeColorOptions);
  int sliderStep = 5;

  /// 显示精度 / 输入取整档位：0.1 / 1 / 5 / 10 mm。
  ///
  /// 小于 1 时按 1 位小数显示，否则整数显示。
  double displayPrecision = 1;
  DeformationMode deformationMode = DeformationMode.forgingConvention;
  AspectRatioMode aspectRatioMode = AspectRatioMode.sideLength;
  double density = 4.51;
  String alloyGradeName = kDefaultAlloyGrades.first.name;
  List<AlloyGrade> alloyGrades = List.of(kDefaultAlloyGrades);
  WeightUnit weightUnit = WeightUnit.kg;

  /// 只读重量（净重、摘要）的显示单位模式。
  WeightDisplayMode weightDisplayMode = WeightDisplayMode.auto;

  /// 界面动画开关（纯展示设置，不进入计算方案与撤销栈）。
  bool animationsEnabled = true;

  /// 触觉反馈开关（纯展示设置）。
  bool hapticsEnabled = true;

  /// 设置是否已从持久化存储加载完成。
  bool loaded = false;

  ThemeColorOption get themeColorOption => themeColorOptions.firstWhere(
    (o) => o.name == themeColorName,
    orElse: () => themeColorOptions.first,
  );

  bool get isCustomGrade => alloyGradeName == '自定义';

  /// 显示小数位：精度小于 1 时保留 1 位小数。
  int get displayDecimals =>
      displayPrecision > 0 && displayPrecision < 1 ? 1 : 0;

  String get weightUnitLabel => weightUnit.name;

  /// 应用密度与牌号名（"自定义" 等），由调用方负责联动重算与保存。
  void applyDensity(String gradeName, double d) {
    alloyGradeName = gradeName;
    density = d;
  }

  void addGrade(String name, double densityValue) {
    final trimmed = name.trim();
    if (trimmed.isEmpty || densityValue <= 0) return;
    if (alloyGrades.any((g) => g.name == trimmed)) return;
    alloyGrades = [...alloyGrades, AlloyGrade(trimmed, densityValue)];
  }

  /// 更新牌号；返回当前选中的牌号是否被影响（需要联动重算）。
  bool updateGrade(String oldName, String newName, double densityValue) {
    final idx = alloyGrades.indexWhere((g) => g.name == oldName);
    if (idx < 0) return false;
    final trimmed = newName.trim();
    if (trimmed.isEmpty || densityValue <= 0) return false;
    if (trimmed != oldName && alloyGrades.any((g) => g.name == trimmed)) {
      return false;
    }
    alloyGrades = [...alloyGrades]..[idx] = AlloyGrade(trimmed, densityValue);
    final affectsSelected = alloyGradeName == oldName;
    if (affectsSelected) applyDensity(trimmed, densityValue);
    return affectsSelected;
  }

  /// 删除牌号；返回当前选中的牌号是否被删除。
  bool removeGrade(String name) {
    if (alloyGrades.length <= 1) return false;
    final idx = alloyGrades.indexWhere((g) => g.name == name);
    if (idx < 0) return false;
    alloyGrades = [...alloyGrades]..removeAt(idx);
    if (alloyGradeName == name) {
      alloyGradeName = '自定义';
      return true;
    }
    return false;
  }

  void toggleWeightUnit() {
    weightUnit = weightUnit == WeightUnit.kg ? WeightUnit.g : WeightUnit.kg;
  }
}
