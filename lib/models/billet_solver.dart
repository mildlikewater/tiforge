import 'base_params.dart';
import 'sequence.dart';

/// 反算结果：由成品尺寸反推出的毛坯重量与尺寸。
class BilletSolution {
  const BilletSolution({
    required this.targetVolume,
    required this.billetVolume,
    required this.weightKg,
    required this.sideOrDiameter,
    required this.length,
    required this.isSquare,
    required this.fixedLength,
  });

  /// 成品体积（mm³）。
  final double targetVolume;

  /// 所需毛坯体积（mm³，已扣除损耗）。
  final double billetVolume;

  /// 所需毛坯重量（kg）。
  final double weightKg;

  /// 毛坯边长（方坯）或直径（圆坯），mm。
  final double sideOrDiameter;

  /// 毛坯长度，mm。
  final double length;

  final bool isSquare;

  /// 是否以长度为固定项：为 true 时边长/直径由长度推出，反之亦然。
  final bool fixedLength;
}

/// 独立的反算器：给定成品形状、损耗与毛坯条件，反推所需毛坯。
///
/// 与计算页的序列无关，只做一次性换算。
class BilletSolver {
  BilletSolver._();

  /// [lossPercent] 为 0~100 (%)；[fixedValue] 为固定项数值（mm）。
  static BilletSolution? solve({
    required StepSnapshot target,
    required double density,
    required double lossPercent,
    required bool billetIsSquare,
    required bool fixedLength,
    required double fixedValue,
  }) {
    if (!density.isFinite || density <= 0) return null;
    if (!lossPercent.isFinite || lossPercent < 0 || lossPercent >= 100) {
      return null;
    }
    if (!fixedValue.isFinite || fixedValue <= 0) return null;

    final step = SequenceStep.fromSnapshot(target);
    if (step == null) return null;
    final targetVolume = step.volume;
    if (!targetVolume.isFinite || targetVolume <= 0) return null;

    final billetVolume = targetVolume / (1 - lossPercent / 100);
    final weightKg = billetVolume * density * 1e-6;
    if (!billetVolume.isFinite || !weightKg.isFinite) return null;

    if (fixedLength) {
      final length = fixedValue;
      final area = billetVolume / length;
      final side = BaseParams.areaToSide(area, billetIsSquare);
      if (!side.isFinite || side <= 0) return null;
      return BilletSolution(
        targetVolume: targetVolume,
        billetVolume: billetVolume,
        weightKg: weightKg,
        sideOrDiameter: side,
        length: length,
        isSquare: billetIsSquare,
        fixedLength: true,
      );
    }

    final side = fixedValue;
    final area = BaseParams.sideToArea(side, billetIsSquare);
    if (!area.isFinite || area <= 0) return null;
    final length = billetVolume / area;
    if (!length.isFinite || length <= 0) return null;
    return BilletSolution(
      targetVolume: targetVolume,
      billetVolume: billetVolume,
      weightKg: weightKg,
      sideOrDiameter: side,
      length: length,
      isSquare: billetIsSquare,
      fixedLength: false,
    );
  }
}
