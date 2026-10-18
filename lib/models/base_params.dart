import 'dart:math' as math;
import 'forge_types.dart';

/// 毛坯参数与 LIFO 修改顺序。
///
/// 三个参数中用户最近修改的两个为"主动参数"，第三个为"被动参数"，
/// 被动参数由体积守恒自动推导。类本身不触发通知，由上层协调器负责。
class BaseParams {
  double weight = 0.0;
  double sideOrDiameter = 0.0;
  double length = 0.0;
  ShapeType shapeType = ShapeType.square;

  /// LIFO 修改顺序（最近修改在前）。
  final List<ParamType> modOrder = [
    ParamType.side,
    ParamType.length,
    ParamType.weight,
  ];

  bool get isSquare => shapeType == ShapeType.square;

  double get baseArea => sideToArea(sideOrDiameter, isSquare);

  double get volume => baseArea * length;

  bool get hasBaseValues => weight > 0 && sideOrDiameter > 0 && length > 0;

  bool isParamActive(ParamType type) => modOrder.indexOf(type) < 2;

  /// 最近一次修改的参数（界面只高亮这一个，避免多个主色边框）。
  bool isParamLatest(ParamType type) =>
      modOrder.isNotEmpty && modOrder.first == type;

  /// 赋值并提升该参数的 LIFO 优先级。
  void set(ParamType type, double v) {
    switch (type) {
      case ParamType.weight:
        weight = v;
      case ParamType.side:
        sideOrDiameter = v;
      case ParamType.length:
        length = v;
    }
    bumpModOrder(type);
  }

  void bumpModOrder(ParamType type) {
    modOrder.remove(type);
    modOrder.insert(0, type);
  }

  /// 由最近两次修改的参数推导第三个（被动参数）。
  void recalculatePassive(double density) {
    final passive = modOrder[2];

    switch (passive) {
      case ParamType.weight:
        if (sideOrDiameter > 0 && length > 0) {
          weight = baseArea * length * density * 1e-6;
        }
      case ParamType.side:
        if (weight > 0 && length > 0 && density > 0) {
          final a = weight / (length * density * 1e-6);
          sideOrDiameter = areaToSide(a, isSquare);
        }
      case ParamType.length:
        if (weight > 0 && sideOrDiameter > 0 && density > 0) {
          length = weight / (baseArea * density * 1e-6);
        }
    }
  }

  /// 截面积 → 边长/直径。
  static double areaToSide(double area, bool isSquare) {
    if (area <= 0) return 0;
    return isSquare ? math.sqrt(area) : 2 * math.sqrt(area / math.pi);
  }

  /// 边长/直径 → 截面积。
  static double sideToArea(double side, bool isSquare) {
    if (side <= 0) return 0;
    return isSquare ? side * side : math.pi * (side / 2) * (side / 2);
  }

  /// 截面等效直径（与截面积相同的圆的直径），圆柱即实际直径。
  static double equivalentDiameter(double area) {
    if (area <= 0) return 0;
    return 2 * math.sqrt(area / math.pi);
  }
}
