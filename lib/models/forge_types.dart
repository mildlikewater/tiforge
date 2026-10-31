import 'dart:ui' show Color;

/// 毛坯的截面形状（顶部输入卡片只支持方坯与圆坯）。
enum ShapeType { square, round }

/// 计算卡片可选的形状：方坯、圆坯，以及"成品锻造"的板坯、环/管、台阶。
///
/// 前两种可在卡片间转换并计算变形量与高径比；后三种为成品形状，
/// 不再计算变形量与高径比，只按体积守恒换算尺寸。
enum StepShape {
  square('方坯', ['边长', '长度']),
  round('圆坯', ['直径', '长度']),
  plate('板坯', ['长', '宽', '高']),
  ring('环/管', ['内径', '外径', '高']),
  stepped('台阶', ['直径1', '长度1', '直径2', '长度2']);

  const StepShape(this.label, this.fieldLabels);

  /// 形状名称（形状选择框中显示）。
  final String label;

  /// 各尺寸参数的标签，顺序即卡片上从左到右的顺序。
  final List<String> fieldLabels;

  int get fieldCount => fieldLabels.length;

  /// 是否属于可计算变形量与高径比的"方坯/圆坯"。
  bool get isSquareRound => this == StepShape.square || this == StepShape.round;
}

/// 形状选择框中的排列顺序（2 行 3 列，右下角预留空白）。
const List<StepShape> kStepShapeOptions = [
  StepShape.square,
  StepShape.round,
  StepShape.plate,
  StepShape.ring,
  StepShape.stepped,
];

/// 毛坯三个参数：重量 / 边长直径 / 长度。
enum ParamType { weight, side, length }

/// 理论重量显示单位。
enum WeightUnit { kg, g }

/// 只读重量的显示单位模式（不影响输入单位）。
enum WeightDisplayMode {
  /// 自动：小于 1 kg 用 g，否则用 kg。
  auto,

  /// 固定 kg。
  kg,

  /// 固定 g。
  g,
}

/// 卡片派生信息（标签 + 已格式化的数值），供卡片底部展示。
class StepStat {
  const StepStat(this.label, this.value);

  final String label;
  final String value;
}

/// 主题模式：浅色 / 深色 / 跟随系统。
enum ThemeModeSetting { light, dark, system }

/// 变形量计算方式。
enum DeformationMode {
  /// 一律使用截面变化率：(原截面积 − 当前截面积) / 原截面积。
  /// 镦粗（面积增大）与拔长（面积减小）口径相同，数值可能偏大。
  areaChange,

  /// 锻造惯例：镦粗按高度压缩率、拔长按截面收缩率。
  /// 即 (原截面积 − 当前截面积) / max(原截面积, 当前截面积)。
  forgingConvention,
}

/// 方坯高径比的分母选择（圆柱始终用直径）。
enum AspectRatioMode {
  /// 等效直径（与截面积相同的圆的直径）。
  equivalentDiameter,

  /// 方坯直接用边长（长度 ÷ 边长）。
  sideLength,
}

/// 主题色选项。
class ThemeColorOption {
  const ThemeColorOption(this.name, this.seed);

  final String name;
  final Color seed;

  Map<String, Object?> toJson() => {
    'name': name,
    'argb': seed.toARGB32(),
  };

  /// 解析持久化的颜色；非法项返回 null。
  static ThemeColorOption? fromJson(Object? raw) {
    if (raw is! Map) return null;
    final name = raw['name'];
    final argb = raw['argb'];
    if (name is! String || name.trim().isEmpty || argb is! int) {
      return null;
    }
    return ThemeColorOption(
      name.trim(),
      Color(0xFF000000 | (argb & 0xFFFFFF)),
    );
  }
}

/// 可选主题色（当前版本只提供浅色，色种保留给后续深色适配）。
/// 各色均为降低饱和度后的柔和版本，避免界面颜色过艳。
const List<ThemeColorOption> kThemeColorOptions = [
  ThemeColorOption('蓝色', Color(0xFF1A68B2)),
  ThemeColorOption('靛蓝', Color(0xFF42528C)),
  ThemeColorOption('青色', Color(0xFF26736D)),
  ThemeColorOption('绿色', Color(0xFF3B7A4A)),
  ThemeColorOption('橙色', Color(0xFFC4703F)),
  ThemeColorOption('红色', Color(0xFFB54545)),
  ThemeColorOption('紫色', Color(0xFF6C4F8C)),
  ThemeColorOption('蓝灰', Color(0xFF4A5B66)),
];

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

/// 按显示精度格式化尺寸：精度小于 1 时保留 1 位小数，否则整数。
String formatDimension(double v, double precision) {
  if (!v.isFinite) return '--';
  final decimals = precision > 0 && precision < 1 ? 1 : 0;
  final rounded = precision > 0 ? (v / precision).round() * precision : v;
  return rounded.toStringAsFixed(decimals);
}
