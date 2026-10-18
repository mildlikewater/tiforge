import 'package:flutter/material.dart';

/// 统一尺寸：所有可编辑控件同一高度，所有卡片同一内边距与圆角。
const double kTileHeight = 56;
const double kPagePadding = 16;
const double kCardPadding = 12;
const double kCardGap = 10;
const double kRowGap = 10;
const double kHeaderHeight = 44;

const double kRadiusChip = 8;
const double kRadiusControl = 12;
const double kRadiusCard = 16;
const double kRadiusPill = 999;

/// 浅色版中性色（唯一来源，避免各处手写 alpha）。
class AppPalette {
  const AppPalette._();

  static const Color page = Color(0xFFF2F4F7);
  static const Color surface = Color(0xFFFFFFFF);
  static const Color fill = Color(0xFFF5F7F9);
  static const Color fillStrong = Color(0xFFF1F3F6);
  static const Color hairline = Color(0x17101A21);
  static const Color hairlineStrong = Color(0x29101A21);
  static const Color ink = Color(0xFF141A21);
  static const Color inkSecondary = Color(0xFF5B6673);
  static const Color inkTertiary = Color(0xFF8B96A3);
}

/// 五档字号：22 页面标题 / 15 大数值 / 13 正文 / 11 辅助 / 10 标签。
class AppTextStyles {
  const AppTextStyles._();

  static const List<FontFeature> tabular = [FontFeature.tabularFigures()];

  static const TextStyle pageTitle = TextStyle(
    fontSize: 22,
    fontWeight: FontWeight.w600,
    letterSpacing: .2,
  );

  static const TextStyle sectionTitle = TextStyle(
    fontSize: 12,
    fontWeight: FontWeight.w600,
    letterSpacing: .4,
  );

  static const TextStyle body = TextStyle(fontSize: 13);
  static const TextStyle caption = TextStyle(fontSize: 11);
  static const TextStyle label = TextStyle(fontSize: 10);

  /// 数值统一使用等宽数字，避免跳动与宽度不齐。
  static TextStyle value({
    double size = 18,
    FontWeight weight = FontWeight.w600,
    Color? color,
  }) {
    return TextStyle(
      fontSize: size,
      fontWeight: weight,
      letterSpacing: .1,
      fontFeatures: tabular,
      color: color,
    );
  }

  static TextStyle numeric({
    double size = 13,
    FontWeight weight = FontWeight.w600,
    Color? color,
  }) {
    return TextStyle(
      fontSize: size,
      fontWeight: weight,
      fontFeatures: tabular,
      color: color,
    );
  }
}

/// 卡片：白底 + 1px 细边 + r16，无阴影。
BoxDecoration appCardDecoration({Color color = AppPalette.surface}) {
  return BoxDecoration(
    color: color,
    borderRadius: BorderRadius.circular(kRadiusCard),
    border: Border.all(color: AppPalette.hairline),
  );
}

/// 输入 tile：填充 + 细边 + r12；选中/编辑时主色细边 + 淡主色底。
BoxDecoration appTileDecoration(
  Color primary, {
  bool active = false,
  bool rejected = false,
  Color? error,
}) {
  final borderColor = rejected
      ? (error ?? Colors.red)
      : (active ? primary : AppPalette.hairline);
  return BoxDecoration(
    color: active && !rejected
        ? Color.alphaBlend(primary.withValues(alpha: .055), AppPalette.surface)
        : AppPalette.fill,
    borderRadius: BorderRadius.circular(kRadiusControl),
    border: Border.all(color: borderColor, width: active || rejected ? 1.2 : 1),
  );
}

/// 选中态淡主色底。
Color appTint(Color primary, [double alpha = .10]) {
  return Color.alphaBlend(
    primary.withValues(alpha: alpha),
    AppPalette.surface,
  );
}
