import 'dart:math' as math;
import 'base_params.dart';
import 'forge_types.dart';

/// 镦拔序列控制器：自由增删的串联计算卡片。
///
/// 每张卡片记录截面积与长度（体积守恒，长度 = 体积 / 截面积）。
/// 编辑某张卡后，从它往后按各段原有面积比例级联重算。
/// 不触发通知，由上层协调器负责。
class SequenceController {
  SequenceController(this.base);

  final BaseParams base;
  final List<ForgingSequenceStep> _steps = [];

  List<ForgingSequenceStep> get steps => List.unmodifiable(_steps);

  int get count => _steps.length;

  ForgingSequenceStep? stepAt(int index) =>
      (index < 0 || index >= _steps.length) ? null : _steps[index];

  bool stepIsSquare(int index) => stepAt(index)?.isSquare ?? base.isSquare;

  /// 卡片边长/直径按取整规则显示。
  double stepSide(int index, int rounding) {
    final s = stepAt(index);
    return s == null
        ? 0
        : roundValue(
            BaseParams.areaToSide(s.area, s.isSquare),
            rounding,
          );
  }

  /// 卡片长度按取整规则显示。
  double stepLength(int index, int rounding) {
    final s = stepAt(index);
    return s == null ? 0 : roundValue(s.length, rounding);
  }

  /// 该步变形量：截面积增减量 / 原截面积（原截面积 = 上一步，第一张为毛坯）。
  /// 返回 (原截面积 - 当前截面积) / 原截面积，拔长为正、镦粗为负。
  /// [mode] 为 [DeformationMode.forgingConvention] 时，镦粗改用高度压缩率。
  double stepDeformation(int index, DeformationMode mode) {
    final s = stepAt(index);
    if (s == null) return 0;
    final prev = index == 0 ? base.baseArea : _steps[index - 1].area;
    if (s.area <= 0 || prev <= 0) return 0;
    final diff = prev - s.area;
    switch (mode) {
      case DeformationMode.areaChange:
        return diff / prev;
      case DeformationMode.forgingConvention:
        // 镦粗（面积增大）按高度压缩率 (A1−A0)/A1，拔长按截面收缩率 (A0−A1)/A0，
        // 统一为 (A0−A1)/max(A0, A1)，符号语义保持不变。
        return diff / math.max(prev, s.area);
    }
  }

  /// 镦/拔自动判断：截面积变大 = 镦，变小 = 拔，完全相同 = “-”。
  String stepLabel(int index) {
    final s = stepAt(index);
    if (s == null) return '-';
    final diff = s.area - (index == 0 ? base.baseArea : _steps[index - 1].area);
    if (diff > 1e-9) return '镦';
    if (diff < -1e-9) return '拔';
    return '-';
  }

  /// 该步变形后的高径比：长度 / 参考直径。
  /// 圆柱始终为长度/直径；方坯的分母按 [mode] 取等效直径或边长。
  double stepAspectRatio(int index, AspectRatioMode mode) {
    final s = stepAt(index);
    if (s == null) return 0;
    final double ref;
    switch (mode) {
      case AspectRatioMode.equivalentDiameter:
        ref = BaseParams.equivalentDiameter(s.area);
      case AspectRatioMode.sideLength:
        // 圆柱的"边长"即直径（面积相同），方坯直接用边长。
        ref = s.isSquare
            ? math.sqrt(s.area)
            : BaseParams.equivalentDiameter(s.area);
    }
    if (ref <= 0) return 0;
    return s.length / ref;
  }

  /// 新增一张卡片，默认复制上一张（第一张复制毛坯），变形量为 0、显示“-”。
  void add() {
    final last = _steps.isEmpty ? null : _steps.last;
    final prevArea = last?.area ?? base.baseArea;
    final prevSquare = last?.isSquare ?? base.isSquare;
    _steps.add(
      ForgingSequenceStep(
        isSquare: prevSquare,
        area: prevArea,
        length: base.volume / prevArea,
      ),
    );
  }

  void remove(int index) {
    if (index < 0 || index >= _steps.length) return;
    _steps.removeAt(index);
  }

  void setShape(int index, ShapeType type) {
    final s = stepAt(index);
    if (s == null) return;
    s.isSquare = type == ShapeType.square;
  }

  void setSide(int index, double sideOrDiam, int rounding) {
    final s = stepAt(index);
    if (s == null || !sideOrDiam.isFinite || sideOrDiam <= 0) return;
    final rounded = roundValue(sideOrDiam, rounding);
    if (rounded <= 0) return;
    final oldAreas = _snapshotAreas();
    s.area = BaseParams.sideToArea(rounded, s.isSquare);
    s.length = base.volume / s.area;
    _applyPropagation(oldAreas, index);
  }

  void setLength(int index, double len, int rounding) {
    final s = stepAt(index);
    if (s == null || !len.isFinite || len <= 0) return;
    final rounded = roundValue(len, rounding);
    if (rounded <= 0) return;
    final oldAreas = _snapshotAreas();
    s.area = base.volume / rounded;
    s.length = rounded;
    _applyPropagation(oldAreas, index);
  }

  /// 毛坯参数变化后保持各段面积比例重新串联。
  void syncToBase(double oldBaseArea) {
    if (_steps.isEmpty) return;
    final v = base.volume;
    if (v <= 0) return;
    final oldAreas = _snapshotAreas();
    if (oldBaseArea > 0 && base.baseArea > 0) {
      _steps[0].area = base.baseArea * (oldAreas[0] / oldBaseArea);
    }
    _steps[0].length = v / _steps[0].area;
    _applyPropagation(oldAreas, 0);
  }

  /// 用 (是否方形, 截面积) 列表整体重建（加载持久化或撤销恢复时使用）。
  void replaceAll(Iterable<(bool, double)> entries) {
    _steps.clear();
    for (final (isSquare, area) in entries) {
      _steps.add(
        ForgingSequenceStep(
          isSquare: isSquare,
          area: area,
          length: base.volume / area,
        ),
      );
    }
  }

  List<double> _snapshotAreas() => [for (final s in _steps) s.area];

  /// 编辑某张卡后，从它往后按各段原有面积比例级联重算。
  void _applyPropagation(List<double> oldAreas, int index) {
    for (var j = index + 1; j < _steps.length; j++) {
      _steps[j].area =
          _steps[j - 1].area * (oldAreas[j] / oldAreas[j - 1]);
      _steps[j].length = base.volume / _steps[j].area;
    }
  }

  /// 按取整规则取整（供显示与编辑校验复用）。
  static double roundValue(double v, int rounding) {
    if (rounding <= 0) return v;
    return (v / rounding).round() * rounding.toDouble();
  }
}
