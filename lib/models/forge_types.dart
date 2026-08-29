import 'dart:ui' show Color;

/// 毛坯/卡片的截面形状。
enum ShapeType { square, round }

/// 毛坯三个参数：重量 / 边长直径 / 长度。
enum ParamType { weight, side, length }

/// 理论重量显示单位。
enum WeightUnit { kg, g }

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
