import 'package:flutter/material.dart';

import 'design_tokens.dart';

/// 应用唯一的浅色主题：中性色固定，主色来自当前主题色种子。
///
/// 规则：
/// - 页面底色 [AppPalette.page]，卡片白底 + 1px 细边，无阴影；
/// - 只有浮层（键盘、弹出菜单、弹窗）允许阴影；
/// - 输入控件统一 56 高、r12；数值统一等宽数字。
ThemeData buildAppTheme(Color seed) {
  final base = ColorScheme.fromSeed(seedColor: seed);
  final scheme = base.copyWith(
    surface: AppPalette.surface,
    onSurface: AppPalette.ink,
    onSurfaceVariant: AppPalette.inkSecondary,
    surfaceContainerLowest: AppPalette.surface,
    surfaceContainerLow: AppPalette.fill,
    surfaceContainer: AppPalette.fill,
    surfaceContainerHigh: AppPalette.fillStrong,
    surfaceContainerHighest: AppPalette.fill,
    outline: AppPalette.inkTertiary,
    outlineVariant: AppPalette.hairlineStrong,
  );

  final typography = Typography.material2021().black;
  final titleStyle = typography.titleLarge!.copyWith(
    fontSize: 22,
    fontWeight: FontWeight.w600,
    letterSpacing: .2,
    color: AppPalette.ink,
  );
  final bodyStyle = typography.bodyMedium!.copyWith(color: AppPalette.ink);
  final labelStyle = typography.labelLarge!;
  const shadow = Color(0x33101A21);

  return ThemeData(
    useMaterial3: true,
    colorScheme: scheme,
    scaffoldBackgroundColor: AppPalette.page,
    appBarTheme: AppBarTheme(
      backgroundColor: AppPalette.page,
      surfaceTintColor: Colors.transparent,
      foregroundColor: AppPalette.ink,
      elevation: 0,
      scrolledUnderElevation: 0,
      toolbarHeight: kHeaderHeight,
      titleSpacing: kPagePadding,
      centerTitle: false,
      titleTextStyle: titleStyle,
      iconTheme: const IconThemeData(size: 20, color: AppPalette.ink),
      actionsIconTheme: const IconThemeData(size: 20, color: AppPalette.ink),
    ),
    dividerTheme: const DividerThemeData(
      color: AppPalette.hairline,
      thickness: 1,
      space: 1,
    ),
    popupMenuTheme: PopupMenuThemeData(
      color: AppPalette.surface,
      surfaceTintColor: Colors.transparent,
      elevation: 8,
      shadowColor: shadow,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(kRadiusCard),
        side: const BorderSide(color: AppPalette.hairline),
      ),
      textStyle: bodyStyle,
      menuPadding: const EdgeInsets.symmetric(vertical: 6),
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: AppPalette.surface,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(kRadiusCard),
        side: const BorderSide(color: AppPalette.hairline),
      ),
      titleTextStyle: typography.titleMedium!.copyWith(
        fontSize: 17,
        fontWeight: FontWeight.w600,
        color: AppPalette.ink,
      ),
      contentTextStyle: bodyStyle.copyWith(color: AppPalette.inkSecondary),
    ),
    bottomSheetTheme: const BottomSheetThemeData(
      backgroundColor: AppPalette.surface,
      surfaceTintColor: Colors.transparent,
      modalBackgroundColor: AppPalette.surface,
      elevation: 0,
      modalElevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
    ),
    snackBarTheme: SnackBarThemeData(
      backgroundColor: AppPalette.ink,
      contentTextStyle: bodyStyle.copyWith(color: Colors.white),
      behavior: SnackBarBehavior.floating,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(kRadiusControl),
      ),
      elevation: 0,
    ),
    switchTheme: SwitchThemeData(
      thumbColor: WidgetStateProperty.resolveWith((states) {
        return states.contains(WidgetState.selected)
            ? Colors.white
            : AppPalette.inkTertiary;
      }),
      trackColor: WidgetStateProperty.resolveWith((states) {
        return states.contains(WidgetState.selected)
            ? scheme.primary
            : AppPalette.fillStrong;
      }),
      trackOutlineColor: WidgetStateProperty.resolveWith((states) {
        return states.contains(WidgetState.selected)
            ? scheme.primary
            : AppPalette.hairlineStrong;
      }),
      materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(
        foregroundColor: scheme.primary,
        textStyle: labelStyle.copyWith(
          fontSize: 13,
          fontWeight: FontWeight.w600,
        ),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(kRadiusControl),
        ),
      ),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(kRadiusControl),
        ),
        textStyle: labelStyle.copyWith(
          fontSize: 14,
          fontWeight: FontWeight.w600,
        ),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(kRadiusControl),
        ),
        textStyle: labelStyle.copyWith(
          fontSize: 13,
          fontWeight: FontWeight.w600,
        ),
      ),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: AppPalette.fill,
      isDense: true,
      contentPadding: const EdgeInsets.symmetric(
        horizontal: 12,
        vertical: 14,
      ),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(kRadiusControl),
        borderSide: const BorderSide(color: AppPalette.hairline),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(kRadiusControl),
        borderSide: const BorderSide(color: AppPalette.hairline),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(kRadiusControl),
        borderSide: BorderSide(color: scheme.primary, width: 1.2),
      ),
      errorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(kRadiusControl),
        borderSide: BorderSide(color: scheme.error, width: 1.2),
      ),
      focusedErrorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(kRadiusControl),
        borderSide: BorderSide(color: scheme.error, width: 1.2),
      ),
      labelStyle: const TextStyle(
        fontSize: 12,
        color: AppPalette.inkSecondary,
      ),
      floatingLabelStyle: TextStyle(fontSize: 12, color: scheme.primary),
      hintStyle: const TextStyle(
        fontSize: 12,
        color: AppPalette.inkTertiary,
      ),
    ),
    iconTheme: const IconThemeData(
      size: 20,
      color: AppPalette.inkSecondary,
    ),
    textTheme: const TextTheme(
      bodyLarge: TextStyle(fontSize: 15, color: AppPalette.ink),
      bodyMedium: TextStyle(fontSize: 13, color: AppPalette.ink),
      bodySmall: TextStyle(fontSize: 11, color: AppPalette.inkSecondary),
      labelLarge: TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
    ),
  );
}
