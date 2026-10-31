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

/// 毛坯截面类型。
enum BilletShape { square, round, plate }

/// 板坯反算结果：长 × 宽 × 高。
class PlateBilletSolution {
  const PlateBilletSolution({
    required this.targetVolume,
    required this.billetVolume,
    required this.weightKg,
    required this.dims,
    required this.derivedIndex,
  });

  final double targetVolume;
  final double billetVolume;
  final double weightKg;

  /// [长, 宽, 高]，mm。
  final List<double> dims;

  /// 由体积自动反推的那一格下标（0 长 / 1 宽 / 2 高）。
  final int derivedIndex;

  double get length => dims[0];
  double get width => dims[1];
  double get height => dims[2];
}

/// 独立的反算器：给定成品形状、损耗与毛坯条件，反推所需毛坯。
///
/// 与计算页的序列无关，只做一次性换算。
class BilletSolver {
  BilletSolver._();

  static double? _targetVolumeOf(StepSnapshot target) {
    final step = SequenceStep.fromSnapshot(target);
    if (step == null) return null;
    final volume = step.volume;
    if (!volume.isFinite || volume <= 0) return null;
    return volume;
  }

  static double? _billetVolumeOf(
    double targetVolume,
    double lossPercent,
  ) {
    final billetVolume = targetVolume / (1 - lossPercent / 100);
    if (!billetVolume.isFinite || billetVolume <= 0) return null;
    return billetVolume;
  }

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

    final targetVolume = _targetVolumeOf(target);
    if (targetVolume == null) return null;
    final billetVolume = _billetVolumeOf(targetVolume, lossPercent);
    if (billetVolume == null) return null;
    final weightKg = billetVolume * density * 1e-6;
    if (!weightKg.isFinite) return null;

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

  /// 板坯：长 × 宽 × 高，用另外两格固定、[derivedIndex] 那一格由体积反推。
  static PlateBilletSolution? solvePlate({
    required StepSnapshot target,
    required double density,
    required double lossPercent,
    required List<double> dims,
    required int derivedIndex,
  }) {
    if (!density.isFinite || density <= 0) return null;
    if (!lossPercent.isFinite || lossPercent < 0 || lossPercent >= 100) {
      return null;
    }
    if (dims.length != 3 || derivedIndex < 0 || derivedIndex > 2) {
      return null;
    }
    final fixed = [
      for (var i = 0; i < 3; i++)
        if (i != derivedIndex) dims[i],
    ];
    if (fixed.any((v) => !v.isFinite || v <= 0)) return null;

    final targetVolume = _targetVolumeOf(target);
    if (targetVolume == null) return null;
    final billetVolume = _billetVolumeOf(targetVolume, lossPercent);
    if (billetVolume == null) return null;
    final weightKg = billetVolume * density * 1e-6;
    if (!weightKg.isFinite) return null;

    final derived = billetVolume / (fixed[0] * fixed[1]);
    if (!derived.isFinite || derived <= 0) return null;

    final result = List<double>.of(dims);
    result[derivedIndex] = derived;
    return PlateBilletSolution(
      targetVolume: targetVolume,
      billetVolume: billetVolume,
      weightKg: weightKg,
      dims: result,
      derivedIndex: derivedIndex,
    );
  }
}
