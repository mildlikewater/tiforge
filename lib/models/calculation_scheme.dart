import 'base_params.dart';
import 'forge_types.dart';
import 'sequence.dart';

/// 计算方案：毛坯参数 + 序列卡片 + 牌号/密度的整体存档。
///
/// 只保存计算相关状态，不含全局设置（主题/取整/步长/单位/变形量口径）。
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

  /// 序列卡片快照（形状 + 尺寸）。
  final List<StepSnapshot> steps;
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
    'steps': [for (final s in steps) s.toJson()],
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
    final shapeType =
        ShapeType.values.asNameMap()[json['shape']] ?? ShapeType.square;
    final sideValue = side.toDouble();
    final lengthValue = length.toDouble();
    // 旧格式（[是否方形, 截面积]）需要按方案自身毛坯体积换算长度。
    final volume =
        BaseParams.sideToArea(sideValue, shapeType == ShapeType.square) *
        lengthValue;
    final steps = <StepSnapshot>[];
    final rawSteps = json['steps'];
    if (rawSteps is List) {
      for (final e in rawSteps) {
        final step = _parseStep(e, volume);
        if (step != null) steps.add(step);
      }
    }
    return CalculationScheme(
      name: name,
      weight: weight.toDouble(),
      sideOrDiameter: sideValue,
      length: lengthValue,
      shapeType: shapeType,
      modOrder: _parseModOrder(json['modOrder']),
      steps: steps,
      gradeName: json['grade'] is String
          ? json['grade'] as String
          : kDefaultAlloyGrades.first.name,
      density: json['density'] is num
          ? (json['density'] as num).toDouble()
          : kDefaultAlloyGrades.first.density,
    );
  }

  /// 兼容旧格式：`[是否方形, 截面积]`。
  static StepSnapshot? _parseStep(Object? raw, double volume) {
    if (raw is Map) return StepSnapshot.fromJson(raw);
    if (raw is List &&
        raw.length == 2 &&
        raw[0] is bool &&
        raw[1] is num &&
        (raw[1] as num) > 0) {
      if (volume <= 0) return null;
      final isSquare = raw[0] as bool;
      final area = (raw[1] as num).toDouble();
      return StepSnapshot(
        shape: isSquare ? StepShape.square : StepShape.round,
        values: [BaseParams.areaToSide(area, isSquare), volume / area],
        modOrder: const [0, 1],
      );
    }
    return null;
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
