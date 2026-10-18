import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

/// 全局体验配置：界面动画与触觉反馈开关。
///
/// 由 [AppExperienceScope] 放在 MaterialApp 之上，路由、弹层与键盘浮层里
/// 都能取到，避免每个组件各自读 Provider。
@immutable
class AppExperience {
  const AppExperience({
    required this.motionEnabled,
    required this.hapticsEnabled,
  });

  /// 未包裹作用域时的默认值（开启）。
  static const AppExperience fallback = AppExperience(
    motionEnabled: true,
    hapticsEnabled: true,
  );

  final bool motionEnabled;
  final bool hapticsEnabled;

  /// 按开关与系统"减少动态效果"设置换算动画时长。
  Duration motion(BuildContext context, Duration base) {
    if (!motionEnabled) return Duration.zero;
    if (MediaQuery.maybeDisableAnimationsOf(context) ?? false) {
      return Duration.zero;
    }
    return base;
  }

  void select() {
    if (hapticsEnabled) HapticFeedback.selectionClick();
  }

  void light() {
    if (hapticsEnabled) HapticFeedback.lightImpact();
  }

  void medium() {
    if (hapticsEnabled) HapticFeedback.mediumImpact();
  }

  void heavy() {
    if (hapticsEnabled) HapticFeedback.heavyImpact();
  }

  static AppExperience of(BuildContext context) =>
      context
          .dependOnInheritedWidgetOfExactType<AppExperienceScope>()
          ?.experience ??
      fallback;
}

/// 向子树提供 [AppExperience]。
class AppExperienceScope extends InheritedWidget {
  const AppExperienceScope({
    super.key,
    required this.experience,
    required super.child,
  });

  final AppExperience experience;

  @override
  bool updateShouldNotify(AppExperienceScope oldWidget) =>
      oldWidget.experience.motionEnabled != experience.motionEnabled ||
      oldWidget.experience.hapticsEnabled != experience.hapticsEnabled;
}
