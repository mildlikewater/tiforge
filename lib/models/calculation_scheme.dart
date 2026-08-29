import 'forge_types.dart';

/// 计算方案：毛坯参数 + 序列卡片 + 牌号/密度的整体存档。
///
/// 只保存计算相关状态，不含全局设置（主题/取整/步长/单位/变形量口径）。
/// 序列卡片与持久化格式一致，只存截面积，长度由体积推导。
class CalculationScheme {
  CalculationScheme({
    required this.name,
    required this.weight,
    required this.sideOrDiameter,
    required this.length,
    required this.shapeType,
    required this.modOrder,
    required this.steps,
    required this.gradeName,
    required this.density,
  });

  final String name;
  final double weight;
  final double sideOrDiameter;
  final double length;
  final ShapeType shapeType;
  final List<ParamType> modOrder;

  /// 序列卡片 (是否方形, 截面积)。
  final List<(bool, double)> steps;
  final String gradeName;
  final double density;

  /// 复制并换名（用于"另存为"）。
  CalculationScheme renamed(String newName) => CalculationScheme(
    name: newName,
    weight: weight,
    sideOrDiameter: sideOrDiameter,
    length: length,
    shapeType: shapeType,
    modOrder: List.of(modOrder),
    steps: List.of(steps),
    gradeName: gradeName,
    density: density,
  );

  Map<String, Object?> toJson() => {
    'name': name,
    'weight': weight,
    'side': sideOrDiameter,
    'length': length,
    'shape': shapeType.name,
    'modOrder': [for (final t in modOrder) t.name],
    'steps': [for (final (sq, area) in steps) [sq, area]],
    'grade': gradeName,
    'density': density,
  };

  static CalculationScheme? fromJson(Map<String, Object?> json) {
    final name = json['name'];
    final weight = json['weight'];
    final side = json['side'];
    final length = json['length'];
    if (name is! String || weight is! num || side is! num || length is! num) {
      return null;
    }
    final modOrder = _parseModOrder(json['modOrder']);
    final steps = <(bool, double)>[];
    final rawSteps = json['steps'];
    if (rawSteps is List) {
      for (final e in rawSteps) {
        if (e is List &&
            e.length == 2 &&
            e[0] is bool &&
            e[1] is num &&
            (e[1] as num) > 0) {
          steps.add((e[0] as bool, (e[1] as num).toDouble()));
        }
      }
    }
    return CalculationScheme(
      name: name,
      weight: weight.toDouble(),
      sideOrDiameter: side.toDouble(),
      length: length.toDouble(),
      shapeType:
          ShapeType.values.asNameMap()[json['shape']] ?? ShapeType.square,
      modOrder: modOrder,
      steps: steps,
      gradeName: json['grade'] is String
          ? json['grade'] as String
          : kDefaultAlloyGrades.first.name,
      density: json['density'] is num
          ? (json['density'] as num).toDouble()
          : kDefaultAlloyGrades.first.density,
    );
  }

  static List<ParamType> _parseModOrder(Object? raw) {
    final map = ParamType.values.asNameMap();
    if (raw is List && raw.length == 3) {
      final types = [for (final s in raw) map[s]];
      if (types.every((t) => t != null) && types.toSet().length == 3) {
        return types.cast<ParamType>();
      }
    }
    return [ParamType.side, ParamType.length, ParamType.weight];
  }
}
