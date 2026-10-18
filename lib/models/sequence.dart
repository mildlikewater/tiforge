import 'dart:math' as math;
import 'base_params.dart';
import 'forge_types.dart';

/// 卡片尺寸状态的快照：用于撤销/重做、计算方案与持久化。
///
/// [values] 与 [StepShape.fieldLabels] 一一对应（方坯/圆坯为 [边长或直径, 长度]）。
class StepSnapshot {
  StepSnapshot({
    required this.shape,
    required List<double> values,
    required List<int> modOrder,
    this.lossRate = 0,
  }) : values = List.unmodifiable(values),
       modOrder = List.unmodifiable(modOrder);

  final StepShape shape;
  final List<double> values;

  /// 尺寸修改顺序（最近在前），最后一项为"被动"尺寸。
  final List<int> modOrder;

  /// 本步损耗率（0~0.5 的比例，非百分比）。
  final double lossRate;

  Map<String, Object?> toJson() => {
    's': shape.name,
    'v': values,
    'o': modOrder,
    'l': lossRate,
  };

  static StepSnapshot? fromJson(Object? raw) {
    if (raw is! Map) return null;
    final shape = StepShape.values.asNameMap()[raw['s']];
    if (shape == null) return null;
    final rawValues = raw['v'];
    if (rawValues is! List || rawValues.length != shape.fieldCount) return null;
    final values = <double>[];
    for (final e in rawValues) {
      if (e is! num || !e.isFinite || e < 0) return null;
      values.add(e.toDouble());
    }
    // 兼容旧版本：环/管尺寸曾按 [外径, 内径, 高] 保存，现为 [内径, 外径, 高]。
    // 外径必大于内径，据此判断旧顺序并交换。
    if (shape == StepShape.ring && values[0] > values[1]) {
      final outer = values[0];
      values[0] = values[1];
      values[1] = outer;
    }
    var order = List<int>.generate(shape.fieldCount, (i) => i);
    final rawOrder = raw['o'];
    if (rawOrder is List && rawOrder.length == shape.fieldCount) {
      final parsed = <int>[];
      for (final e in rawOrder) {
        if (e is! int || e < 0 || e >= shape.fieldCount) return null;
        parsed.add(e);
      }
      if (parsed.toSet().length != shape.fieldCount) return null;
      order = parsed;
    }
    final rawLoss = raw['l'];
    final lossRate = rawLoss is num && rawLoss.isFinite
        ? rawLoss.toDouble().clamp(0.0, 0.99).toDouble()
        : 0.0;
    return StepSnapshot(
      shape: shape,
      values: values,
      modOrder: order,
      lossRate: lossRate,
    );
  }
}

/// 卡片尺寸编辑结果，用于界面区分"数值非法"与"无法配平"。
enum StepEditResult {
  /// 修改成功。
  ok,

  /// 数值非法（过小、非有限等）。
  invalidValue,

  /// 尺寸组合无法满足体积守恒。
  unbalanced,
}

/// 镦拔序列中的一张计算卡片。
///
/// 尺寸参数遵循 LIFO：最近修改的尺寸为"主动"尺寸，[modOrder] 的最后一项
/// 为"被动"尺寸，由体积守恒自动推导。所有卡片共用毛坯体积。
sealed class SequenceStep {
  SequenceStep({int? id, List<int>? modOrder, double lossRate = 0})
    : id = id ?? _nextId++,
      _modOrder = modOrder == null ? null : List.of(modOrder),
      lossRate = lossRate.isFinite ? lossRate.clamp(0.0, 0.99).toDouble() : 0;

  static int _nextId = 0;

  /// 尺寸的最小有效值（环/管的内径除外，可为 0）。
  static const double minDimension = 0.01;

  /// 稳定标识，用于界面删除动画的 Key。
  final int id;

  /// 本步损耗率（0~0.99 比例），会累进到后续卡片的体积。
  double lossRate;

  List<int>? _modOrder;

  /// 尺寸修改顺序（最近在前），长度为 [fieldCount]；默认全部尺寸按顺序排列。
  List<int> get modOrder =>
      _modOrder ??= List<int>.generate(fieldCount, (i) => i);

  StepShape get shape;

  int get fieldCount => shape.fieldCount;

  /// 第 [index] 个尺寸的当前值（方坯/圆坯的 0 号为边长或直径）。
  double fieldValue(int index);

  /// 体积（mm³）。
  double get volume;

  /// 轴向长度：方坯/圆坯 = 长度，板坯 = 长，环/管 = 高，台阶 = 长度1 + 长度2。
  double get axialLength;

  /// 等效截面积 = 体积 / 轴向长度。
  double get equivalentArea => axialLength > 0 ? volume / axialLength : 0;

  /// 第 [index] 个尺寸是否为主动尺寸（不随体积自动变化）。
  bool isFieldActive(int index) => modOrder.isNotEmpty && modOrder.last != index;

  /// 第 [index] 个尺寸允许的最小值。
  double minForField(int index) => minDimension;

  /// 当前状态是否有效（各尺寸为正且满足形状约束）。
  bool get isValid {
    for (var i = 0; i < fieldCount; i++) {
      final v = fieldValue(i);
      if (!v.isFinite || v < minForField(i)) return false;
    }
    return volume > 0;
  }

  StepSnapshot snapshot() => StepSnapshot(
    shape: shape,
    values: [for (var i = 0; i < fieldCount; i++) fieldValue(i)],
    modOrder: modOrder,
    lossRate: lossRate,
  );

  /// 按快照恢复尺寸与修改顺序。
  void restore(StepSnapshot s) {
    for (var i = 0; i < s.values.length && i < fieldCount; i++) {
      setFieldRaw(i, s.values[i]);
    }
    modOrder
      ..clear()
      ..addAll(s.modOrder);
    lossRate = s.lossRate;
  }

  /// 写入尺寸值（不做体积校验）。
  void setFieldRaw(int index, double value);

  /// 由体积守恒推导被动尺寸；无法配平时返回 null。
  double? derivePassive(double volume);

  /// 全部尺寸等比缩放（体积按 [ratio]³ 变化）。
  void scaleAll(double ratio);

  /// 修改一个尺寸并按体积重算被动尺寸；失败时状态保持不变。
  StepEditResult editField(int index, double value, double volume) {
    if (index < 0 || index >= fieldCount || !value.isFinite) {
      return StepEditResult.invalidValue;
    }
    if (value < minForField(index)) return StepEditResult.invalidValue;
    final backup = snapshot();
    modOrder
      ..remove(index)
      ..insert(0, index);
    setFieldRaw(index, value);
    final derived = derivePassive(volume);
    if (derived == null ||
        !derived.isFinite ||
        derived < minForField(modOrder.last)) {
      restore(backup);
      return StepEditResult.unbalanced;
    }
    setFieldRaw(modOrder.last, derived);
    return StepEditResult.ok;
  }

  /// 保持主动尺寸不变，按新体积重算被动尺寸。
  bool rescaleToVolume(double volume) {
    final derived = derivePassive(volume);
    if (derived == null ||
        !derived.isFinite ||
        derived < minForField(modOrder.last)) {
      return false;
    }
    setFieldRaw(modOrder.last, derived);
    return true;
  }

  /// 由快照重建卡片；数据非法时返回 null。
  static SequenceStep? fromSnapshot(StepSnapshot s, {int? id}) {
    final v = s.values;
    switch (s.shape) {
      case StepShape.square:
      case StepShape.round:
        if (!_validDim(v[0]) || !_validDim(v[1])) return null;
        return SquareRoundStep(
          isSquare: s.shape == StepShape.square,
          side: v[0],
          length: v[1],
          modOrder: s.modOrder,
          lossRate: s.lossRate,
          id: id,
        );
      case StepShape.plate:
        if (!_validDim(v[0]) || !_validDim(v[1]) || !_validDim(v[2])) {
          return null;
        }
        return PlateStep(
          length: v[0],
          width: v[1],
          height: v[2],
          modOrder: s.modOrder,
          lossRate: s.lossRate,
          id: id,
        );
      case StepShape.ring:
        if (!_validDim(v[1]) || v[0] < 0 || v[0] >= v[1] || !_validDim(v[2])) {
          return null;
        }
        return RingStep(
          inner: v[0],
          outer: v[1],
          height: v[2],
          modOrder: s.modOrder,
          lossRate: s.lossRate,
          id: id,
        );
      case StepShape.stepped:
        if (!_validDim(v[0]) ||
            !_validDim(v[1]) ||
            !_validDim(v[2]) ||
            !_validDim(v[3])) {
          return null;
        }
        return SteppedStep(
          d1: v[0],
          l1: v[1],
          d2: v[2],
          l2: v[3],
          modOrder: s.modOrder,
          lossRate: s.lossRate,
          id: id,
        );
    }
  }

  static bool _validDim(double v) => v.isFinite && v >= minDimension;
}

/// 方坯 / 圆坯：边长（或直径）与长度，体积 = 截面积 × 长度。
final class SquareRoundStep extends SequenceStep {
  SquareRoundStep({
    required this.isSquare,
    required this.side,
    required this.length,
    super.id,
    super.modOrder,
    super.lossRate,
  });

  bool isSquare;
  double side;
  double length;

  @override
  StepShape get shape => isSquare ? StepShape.square : StepShape.round;

  /// 截面积（mm²）。
  double get area => BaseParams.sideToArea(side, isSquare);

  @override
  double get volume => area * length;

  @override
  double get axialLength => length;

  @override
  double fieldValue(int index) => index == 0 ? side : length;

  @override
  void setFieldRaw(int index, double value) {
    if (index == 0) {
      side = value;
    } else {
      length = value;
    }
  }

  @override
  double? derivePassive(double volume) {
    if (modOrder.last == 0) {
      if (length <= 0) return null;
      return BaseParams.areaToSide(volume / length, isSquare);
    }
    if (side <= 0) return null;
    return volume / area;
  }

  @override
  void scaleAll(double ratio) {
    side *= ratio;
    length *= ratio;
  }

  /// 方坯 / 圆坯互转：保持截面积不变。
  void switchSquare(bool square) {
    final a = area;
    isSquare = square;
    side = BaseParams.areaToSide(a, square);
  }
}

/// 板坯（长 × 宽 × 高，长边为锻造轴向）。
final class PlateStep extends SequenceStep {
  PlateStep({
    required this.length,
    required this.width,
    required this.height,
    super.id,
    super.modOrder,
    super.lossRate,
  });

  double length;
  double width;
  double height;

  @override
  StepShape get shape => StepShape.plate;

  @override
  double get volume => length * width * height;

  @override
  double get axialLength => length;

  @override
  double fieldValue(int index) => switch (index) {
    0 => length,
    1 => width,
    _ => height,
  };

  @override
  void setFieldRaw(int index, double value) {
    switch (index) {
      case 0:
        length = value;
      case 1:
        width = value;
      default:
        height = value;
    }
  }

  @override
  double? derivePassive(double volume) {
    final product = switch (modOrder.last) {
      0 => width * height,
      1 => length * height,
      _ => length * width,
    };
    if (product <= 0) return null;
    return volume / product;
  }

  @override
  void scaleAll(double ratio) {
    length *= ratio;
    width *= ratio;
    height *= ratio;
  }
}

/// 环 / 管（内径、外径、高；高很长时即为管）。
///
/// 尺寸从左到右为内径、外径、高：用户习惯从最左侧开始输入，内径先输入
/// 可以避免"外径小于当前内径"被忽略的问题。
final class RingStep extends SequenceStep {
  RingStep({
    required this.inner,
    required this.outer,
    required this.height,
    super.id,
    super.modOrder,
    super.lossRate,
  });

  double inner;
  double outer;
  double height;

  @override
  StepShape get shape => StepShape.ring;

  @override
  double get volume =>
      math.pi / 4 * (outer * outer - inner * inner) * height;

  @override
  double get axialLength => height;

  /// 壁厚（外径减内径的一半）。
  double get wallThickness => (outer - inner) / 2;

  @override
  double fieldValue(int index) => switch (index) {
    0 => inner,
    1 => outer,
    _ => height,
  };

  @override
  double minForField(int index) =>
      index == 0 ? 0 : SequenceStep.minDimension;

  @override
  void setFieldRaw(int index, double value) {
    switch (index) {
      case 0:
        inner = value;
      case 1:
        outer = value;
      default:
        height = value;
    }
  }

  @override
  double? derivePassive(double volume) {
    switch (modOrder.last) {
      case 0:
        if (height <= 0) return null;
        final squared = outer * outer - 4 * volume / (math.pi * height);
        if (squared < 0) return null;
        return math.sqrt(squared);
      case 1:
        if (height <= 0) return null;
        final squared = inner * inner + 4 * volume / (math.pi * height);
        if (squared <= 0) return null;
        return math.sqrt(squared);
      default:
        final ring = outer * outer - inner * inner;
        if (ring <= 0) return null;
        return volume / (math.pi / 4 * ring);
    }
  }

  @override
  void scaleAll(double ratio) {
    outer *= ratio;
    inner *= ratio;
    height *= ratio;
  }
}

/// 台阶（两段同轴圆柱拼接，直径1/长度1 与 直径2/长度2）。
final class SteppedStep extends SequenceStep {
  SteppedStep({
    required this.d1,
    required this.l1,
    required this.d2,
    required this.l2,
    super.id,
    super.modOrder,
    super.lossRate,
  });

  double d1;
  double l1;
  double d2;
  double l2;

  double get _a1 => math.pi / 4 * d1 * d1;

  double get _a2 => math.pi / 4 * d2 * d2;

  @override
  StepShape get shape => StepShape.stepped;

  @override
  double get volume => _a1 * l1 + _a2 * l2;

  @override
  double get axialLength => l1 + l2;

  /// 台阶总长（两段长度之和）。
  double get totalLength => l1 + l2;

  @override
  double fieldValue(int index) => switch (index) {
    0 => d1,
    1 => l1,
    2 => d2,
    _ => l2,
  };

  @override
  void setFieldRaw(int index, double value) {
    switch (index) {
      case 0:
        d1 = value;
      case 1:
        l1 = value;
      case 2:
        d2 = value;
      default:
        l2 = value;
    }
  }

  @override
  double? derivePassive(double volume) {
    switch (modOrder.last) {
      case 0:
        final remain = volume - _a2 * l2;
        if (remain <= 0 || l1 <= 0) return null;
        return math.sqrt(4 * remain / (math.pi * l1));
      case 1:
        final remain = volume - _a2 * l2;
        if (remain <= 0 || _a1 <= 0) return null;
        return remain / _a1;
      case 2:
        final remain = volume - _a1 * l1;
        if (remain <= 0 || l2 <= 0) return null;
        return math.sqrt(4 * remain / (math.pi * l2));
      default:
        final remain = volume - _a1 * l1;
        if (remain <= 0 || _a2 <= 0) return null;
        return remain / _a2;
    }
  }

  @override
  void scaleAll(double ratio) {
    d1 *= ratio;
    l1 *= ratio;
    d2 *= ratio;
    l2 *= ratio;
  }
}

/// 镦拔序列控制器：自由增删的串联计算卡片。
///
/// 每张卡片都满足"体积 = 毛坯体积"。方坯/圆坯之间编辑时按原有面积比例
/// 级联重算后续连续的方坯/圆坯卡片，遇到成品形状（板坯/环/台阶）即停止。
class SequenceController {
  SequenceController(this.base);

  final BaseParams base;
  final List<SequenceStep> _steps = [];

  List<SequenceStep> get steps => List.unmodifiable(_steps);

  int get count => _steps.length;

  /// 第 [index] 张卡片的体积：毛坯体积依次扣除本卡及之前各卡的损耗。
  double volumeAt(int index) {
    var volume = base.volume;
    final end = index < _steps.length ? index : _steps.length - 1;
    for (var i = 0; i <= end; i++) {
      volume *= 1 - _steps[i].lossRate;
    }
    return volume;
  }

  /// 最后一张卡片的体积（无卡片时即毛坯体积）。
  double get finalVolume => _steps.isEmpty ? base.volume : volumeAt(count - 1);

  /// 截至最后一张卡的累计损耗率（0~1）。
  double get cumulativeLoss => base.volume > 0
      ? (1 - finalVolume / base.volume).clamp(0.0, 1.0).toDouble()
      : 0;

  SequenceStep? stepAt(int index) =>
      (index < 0 || index >= _steps.length) ? null : _steps[index];

  bool isSquareRound(int index) => stepAt(index) is SquareRoundStep;

  /// 上一步是否为方坯/圆坯（第 0 步的"上一步"是毛坯，恒为方坯/圆坯）。
  bool previousIsSquareRound(int index) =>
      index <= 0 || _steps[index - 1] is SquareRoundStep;

  /// 能否显示镦/拔与变形量：本卡与上一步都必须是方坯/圆坯。
  bool canComputeDeformation(int index) =>
      isSquareRound(index) && previousIsSquareRound(index);

  /// 该步变形量：截面积增减量 / 原截面积（原截面积 = 上一步，第一张为毛坯）。
  /// 拔长为正、镦粗为负；不可计算时返回 null。
  double? stepDeformation(int index, DeformationMode mode) {
    if (!canComputeDeformation(index)) return null;
    final s = _steps[index] as SquareRoundStep;
    final prev = index == 0
        ? base.baseArea
        : (_steps[index - 1] as SquareRoundStep).area;
    if (s.area <= 0 || prev <= 0) return null;
    final diff = prev - s.area;
    switch (mode) {
      case DeformationMode.areaChange:
        return diff / prev;
      case DeformationMode.forgingConvention:
        // 镦粗（面积增大）按高度压缩率，拔长按截面收缩率：
        // 统一为 (A0−A1)/max(A0, A1)，符号语义保持不变。
        return diff / math.max(prev, s.area);
    }
  }

  /// 镦/拔自动判断：截面积变大 = 镦，变小 = 拔，无法判断或完全相同 = "-"。
  String stepLabel(int index) {
    if (!canComputeDeformation(index)) return '-';
    final s = _steps[index] as SquareRoundStep;
    final prev = index == 0
        ? base.baseArea
        : (_steps[index - 1] as SquareRoundStep).area;
    final diff = s.area - prev;
    if (diff > 1e-9) return '镦';
    if (diff < -1e-9) return '拔';
    return '-';
  }

  /// 该步变形后的高径比：长度 / 参考直径（仅方坯/圆坯，其余形状返回 null）。
  double? stepAspectRatio(int index, AspectRatioMode mode) {
    final s = stepAt(index);
    if (s is! SquareRoundStep) return null;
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
    if (ref <= 0) return null;
    return s.length / ref;
  }

  /// 卡片第 [field] 个尺寸的显示值（按取整规则取整）。
  double stepFieldValue(int index, int field, double precision) {
    final s = stepAt(index);
    if (s == null || field < 0 || field >= s.fieldCount) return 0;
    return roundValue(s.fieldValue(field), precision);
  }

  /// 修改卡片尺寸并按体积守恒重算被动尺寸；无法配平时不生效。
  StepEditResult setField(int index, int field, double value, double precision) {
    final s = stepAt(index);
    if (s == null || field < 0 || field >= s.fieldCount) {
      return StepEditResult.invalidValue;
    }
    final rounded = roundValue(value, precision);
    if (!rounded.isFinite || rounded < s.minForField(field)) {
      return StepEditResult.invalidValue;
    }
    final volume = volumeAt(index);
    if (volume <= 0) return StepEditResult.invalidValue;
    final oldAreas = _snapshotAreas();
    final result = s.editField(field, rounded, volume);
    if (result != StepEditResult.ok) return result;
    if (s is SquareRoundStep) _applyPropagation(oldAreas, index);
    return StepEditResult.ok;
  }

  /// 切换卡片形状：方/圆互转保持截面积；转为成品形状（或成品互转）时
  /// 按"保留轴向长度 + 推荐比例"重新生成参数。
  bool setShape(int index, StepShape shape) {
    final s = stepAt(index);
    if (s == null || s.shape == shape) return false;
    if (s is SquareRoundStep && shape.isSquareRound) {
      s.switchSquare(shape == StepShape.square);
      return true;
    }
    final volume = volumeAt(index);
    if (volume <= 0) return false;
    final seeded = seedStep(
      shape,
      volume: volume,
      axialLength: s.axialLength,
      equivalentArea: s.equivalentArea,
      id: s.id,
    );
    if (seeded == null) return false;
    seeded.lossRate = s.lossRate;
    _steps[index] = seeded;
    return true;
  }

  /// 新增一张卡片：复制上一张（第一张复制毛坯），新卡默认无损耗。
  void add() {
    if (_steps.isEmpty) {
      _steps.add(
        SquareRoundStep(
          isSquare: base.isSquare,
          side: base.sideOrDiameter,
          length: base.length,
        ),
      );
      return;
    }
    final copy = SequenceStep.fromSnapshot(_steps.last.snapshot());
    if (copy == null) return;
    copy.lossRate = 0;
    _steps.add(copy);
  }

  void remove(int index) {
    if (index < 0 || index >= _steps.length) return;
    _steps.removeAt(index);
    _refitFrom(index);
  }

  /// 设置某张卡的损耗率（百分比 0~50，允许 1 位小数），并重新配平本卡与下游卡片。
  StepEditResult setLossPercent(int index, double percent) {
    final s = stepAt(index);
    if (s == null || !percent.isFinite) return StepEditResult.invalidValue;
    final rounded = (percent * 10).round() / 10;
    if (rounded < 0 || rounded > 50) return StepEditResult.invalidValue;
    final rate = rounded / 100;
    if ((s.lossRate - rate).abs() < 1e-12) return StepEditResult.ok;
    s.lossRate = rate;
    _refitFrom(index);
    return StepEditResult.ok;
  }

  /// 从 [index] 起按各自体积重新配平（损耗或卡片数量变化后调用）。
  void _refitFrom(int index) {
    for (var i = index < 0 ? 0 : index; i < _steps.length; i++) {
      final s = _steps[i];
      final volume = volumeAt(i);
      if (volume > 0 && s.rescaleToVolume(volume)) continue;
      final own = s.volume;
      if (own > 0 && volume > 0) {
        s.scaleAll(math.pow(volume / own, 1 / 3).toDouble());
      }
    }
  }

  /// 卡片快照（用于撤销、方案与持久化）。
  List<StepSnapshot> snapshot() => [for (final s in _steps) s.snapshot()];

  /// 用快照整体重建（加载持久化、方案或撤销恢复时使用）。
  void replaceAll(Iterable<StepSnapshot> entries) {
    _steps.clear();
    var volume = base.volume;
    for (final entry in entries) {
      final step = SequenceStep.fromSnapshot(entry);
      if (step == null) continue;
      volume *= 1 - step.lossRate;
      if (volume > 0 && !step.rescaleToVolume(volume)) {
        final own = step.volume;
        if (own > 0) {
          step.scaleAll(math.pow(volume / own, 1 / 3).toDouble());
        }
      }
      _steps.add(step);
    }
  }

  /// 毛坯参数变化后保持各段关系重新串联。
  ///
  /// 连续方坯/圆坯段按原有面积比例缩放（首段仍与毛坯面积保持比例）；
  /// 成品形状卡片保持主动尺寸、按新体积重算被动尺寸。
  void syncToBase({required double oldBaseArea, required double oldVolume}) {
    if (_steps.isEmpty) return;
    final newBaseVolume = base.volume;
    if (newBaseVolume <= 0) return;
    final oldAreas = _snapshotAreas();

    // 各卡的新旧体积（损耗率不变，仅毛坯体积变化）。
    final newVolumes = <double>[];
    final oldVolumes = <double>[];
    var newVolume = newBaseVolume;
    var previousVolume = oldVolume;
    for (final s in _steps) {
      newVolume *= 1 - s.lossRate;
      previousVolume *= 1 - s.lossRate;
      newVolumes.add(newVolume);
      oldVolumes.add(previousVolume);
    }

    var i = 0;
    while (i < _steps.length) {
      final step = _steps[i];
      if (step is! SquareRoundStep) {
        _rescaleStep(step, newVolumes[i], oldVolumes[i]);
        i++;
        continue;
      }
      var end = i;
      while (end < _steps.length && _steps[end] is SquareRoundStep) {
        end++;
      }
      // 连续方坯/圆坯段 [i, end)
      for (var k = i; k < end; k++) {
        final s = _steps[k] as SquareRoundStep;
        if (k == i) {
          if (i == 0 && oldBaseArea > 0 && base.baseArea > 0 && oldAreas[0] > 0) {
            final newArea = base.baseArea * (oldAreas[0] / oldBaseArea);
            s.side = BaseParams.areaToSide(newArea, s.isSquare);
          }
          // 段首（非首段）保持截面积不变。
        } else {
          final prevOld = oldAreas[k - 1];
          final ownOld = oldAreas[k];
          if (prevOld > 0 && ownOld > 0) {
            final prevArea = (_steps[k - 1] as SquareRoundStep).area;
            final newArea = prevArea * (ownOld / prevOld);
            s.side = BaseParams.areaToSide(newArea, s.isSquare);
          }
        }
        final area = s.area;
        if (area > 0) s.length = newVolumes[k] / area;
      }
      i = end;
    }
  }

  /// 按取整规则取整（供显示与编辑校验复用）。
  static double roundValue(double v, double precision) {
    if (precision <= 0) return v;
    return (v / precision).round() * precision;
  }

  /// 按"保留轴向长度 + 推荐比例"生成目标形状的参数，保证体积守恒。
  static SequenceStep? seedStep(
    StepShape shape, {
    required double volume,
    required double axialLength,
    required double equivalentArea,
    int? id,
  }) {
    if (!volume.isFinite || volume <= 0) return null;
    var axial = axialLength;
    var area = equivalentArea;
    if (!axial.isFinite || axial <= 0 || !area.isFinite || area <= 0) {
      axial = math.pow(volume, 1 / 3).toDouble();
      area = volume / axial;
    }
    final step = switch (shape) {
      StepShape.square || StepShape.round => SquareRoundStep(
        isSquare: shape == StepShape.square,
        side: BaseParams.areaToSide(area, shape == StepShape.square),
        length: axial,
        id: id,
      ),
      StepShape.plate => PlateStep(
        length: axial,
        // 推荐宽:高 = 2:1。
        width: math.sqrt(area / 2) * 2,
        height: math.sqrt(area / 2),
        id: id,
      ),
      StepShape.ring => _seedRing(axial, area, id),
      StepShape.stepped => _seedStepped(axial, area, id),
    };
    return step.isValid ? step : _fallbackSeed(shape, volume, id);
  }

  /// 环/管：内径 = 0.6 × 外径，高度沿用轴向长度。
  static RingStep _seedRing(double height, double area, int? id) {
    final outer = math.sqrt(4 * area / (math.pi * (1 - 0.36)));
    return RingStep(outer: outer, inner: outer * 0.6, height: height, id: id);
  }

  /// 台阶：两段等径，各占一半轴向长度（即把原圆柱一分为二）。
  static SteppedStep _seedStepped(double totalLength, double area, int? id) {
    final diameter = BaseParams.areaToSide(area, false);
    return SteppedStep(
      d1: diameter,
      l1: totalLength / 2,
      d2: diameter,
      l2: totalLength / 2,
      id: id,
    );
  }

  /// 兜底：仅按体积与该形状的典型比例生成。
  static SequenceStep? _fallbackSeed(StepShape shape, double volume, int? id) {
    if (volume <= 0) return null;
    final cube = math.pow(volume, 1 / 3).toDouble();
    final step = switch (shape) {
      StepShape.square => SquareRoundStep(
        isSquare: true,
        side: cube,
        length: cube,
        id: id,
      ),
      StepShape.round => SquareRoundStep(
        isSquare: false,
        side: math.sqrt(4 * volume / (math.pi * cube)),
        length: cube,
        id: id,
      ),
      StepShape.plate => PlateStep(
        length: cube * 2,
        width: cube,
        height: cube / 2,
        id: id,
      ),
      StepShape.ring => _seedRing(cube, volume / cube, id),
      StepShape.stepped => _seedStepped(
        volume / (math.pi / 4 * cube * cube),
        math.pi / 4 * cube * cube,
        id,
      ),
    };
    return step.isValid ? step : null;
  }

  void _rescaleStep(SequenceStep step, double newVolume, double oldVolume) {
    if (step.rescaleToVolume(newVolume)) return;
    final ratio = oldVolume > 0
        ? math.pow(newVolume / oldVolume, 1 / 3).toDouble()
        : 1.0;
    if (ratio.isFinite && ratio > 0) step.scaleAll(ratio);
  }

  List<double> _snapshotAreas() => [
    for (final s in _steps) s is SquareRoundStep ? s.area : 0,
  ];

  /// 编辑某张方坯/圆坯卡后，从它往后按原有面积比例级联重算，
  /// 遇到成品形状卡片即停止。
  void _applyPropagation(List<double> oldAreas, int index) {
    for (var j = index + 1; j < _steps.length; j++) {
      final s = _steps[j];
      final prev = _steps[j - 1];
      if (s is! SquareRoundStep || prev is! SquareRoundStep) break;
      final prevOld = oldAreas[j - 1];
      final ownOld = oldAreas[j];
      if (prevOld <= 0 || ownOld <= 0) break;
      final newArea = prev.area * (ownOld / prevOld);
      if (!newArea.isFinite || newArea <= 0) break;
      s.side = BaseParams.areaToSide(newArea, s.isSquare);
      s.length = volumeAt(j) / newArea;
    }
  }
}
