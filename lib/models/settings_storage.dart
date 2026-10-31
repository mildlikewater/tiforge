import 'dart:convert';
import 'package:shared_preferences/shared_preferences.dart';
import 'app_settings.dart';
import 'base_params.dart';
import 'calculation_scheme.dart';
import 'forge_types.dart';
import 'sequence.dart';

/// 从持久化存储读取的全部数据（已按默认值回退解析完成）。
class StoredData {
  const StoredData({
    required this.modOrder,
    required this.weight,
    required this.sideOrDiameter,
    required this.length,
    required this.shapeType,
    required this.sliderStep,
    required this.displayPrecision,
    required this.deformationMode,
    required this.aspectRatioMode,
    required this.density,
    required this.alloyGradeName,
    required this.themeMode,
    required this.themeColorName,
    required this.themeColorOptions,
    required this.alloyGrades,
    required this.weightUnit,
    required this.weightDisplayMode,
    required this.animationsEnabled,
    required this.hapticsEnabled,
    required this.seqSteps,
    required this.schemes,
    required this.currentSchemeName,
  });

  final List<ParamType>? modOrder;
  final double weight;
  final double sideOrDiameter;
  final double length;
  final ShapeType shapeType;
  final int sliderStep;
  final double displayPrecision;
  final DeformationMode deformationMode;
  final AspectRatioMode aspectRatioMode;
  final double density;
  final String alloyGradeName;
  final ThemeModeSetting themeMode;
  final String themeColorName;
  final List<ThemeColorOption> themeColorOptions;
  final List<AlloyGrade> alloyGrades;
  final WeightUnit weightUnit;
  final WeightDisplayMode weightDisplayMode;
  final bool animationsEnabled;
  final bool hapticsEnabled;

  /// 序列卡片快照（形状 + 尺寸），已过滤非法项。
  final List<StepSnapshot> seqSteps;

  /// 已保存的计算方案列表。
  final List<CalculationScheme> schemes;

  /// 上次退出时的当前方案名（冷启动时恢复；找不到则忽略）。
  final String? currentSchemeName;
}

/// 类型安全的持久化层：集中管理 SharedPreferences 的全部键与格式。
///
/// 键名保持历史格式，升级时无需迁移已有数据。
class SettingsStorage {
  // ---- 读取 ----

  Future<StoredData> load() async {
    final prefs = await SharedPreferences.getInstance();

    // LIFO 修改顺序
    final orderStr = prefs.getStringList('modOrder');
    List<ParamType>? modOrder;
    if (orderStr != null && orderStr.length == 3) {
      final map = ParamType.values.asNameMap();
      final types = [for (final s in orderStr) map[s]];
      if (types.every((t) => t != null) && types.toSet().length == 3) {
        modOrder = types.cast<ParamType>();
      }
    }

    // 自定义牌号列表
    var alloyGrades = List<AlloyGrade>.of(kDefaultAlloyGrades);
    final savedGrades = prefs.getStringList('alloyGrades');
    if (savedGrades != null && savedGrades.isNotEmpty) {
      final parsed = <AlloyGrade>[];
      for (final entry in savedGrades) {
        final parts = entry.split('|');
        if (parts.length == 2) {
          final d = double.tryParse(parts[1]);
          if (d != null && d > 0 && parts[0].trim().isNotEmpty) {
            parsed.add(AlloyGrade(parts[0].trim(), d));
          }
        }
      }
      if (parsed.isNotEmpty) alloyGrades = parsed;
    }

    // 密度与牌号：未存牌号时用存储密度；牌号匹配时以牌号密度为准；
    // 存了牌号但已不存在时记为“自定义”，密度保持存储值。
    var density = prefs.getDouble('density') ?? 4.51;
    var alloyGradeName = kDefaultAlloyGrades.first.name;
    final savedGrade = prefs.getString('alloyGrade');
    if (savedGrade != null) {
      final match = _gradeOf(alloyGrades, savedGrade);
      if (match != null) {
        alloyGradeName = match.name;
        density = match.density;
      } else {
        alloyGradeName = '自定义';
      }
    }

    final weight = prefs.getDouble('baseWeight') ?? 0;
    final sideOrDiameter = prefs.getDouble('baseSide') ?? 0;
    final length = prefs.getDouble('baseLength') ?? 0;
    final shapeType =
        ShapeType.values.asNameMap()[prefs.getString('baseShape')] ??
        ShapeType.square;
    // 旧版序列卡片只存截面积，需要毛坯体积换算长度。
    final volume =
        BaseParams.sideToArea(sideOrDiameter, shapeType == ShapeType.square) *
        length;

    final themeColorOptions = _parseThemeColors(prefs);

    return StoredData(
      modOrder: modOrder,
      weight: weight,
      sideOrDiameter: sideOrDiameter,
      length: length,
      shapeType: shapeType,
      sliderStep: prefs.getInt('sliderStep') ?? 5,
      displayPrecision: _parseDisplayPrecision(prefs),
      deformationMode:
          DeformationMode.values.asNameMap()[
              prefs.getString('deformationMode')] ??
          DeformationMode.forgingConvention,
      aspectRatioMode:
          AspectRatioMode.values.asNameMap()[
              prefs.getString('aspectRatioMode')] ??
          AspectRatioMode.sideLength,
      density: density,
      alloyGradeName: alloyGradeName,
      themeMode:
          ThemeModeSetting.values.asNameMap()[prefs.getString('themeMode')] ??
          ThemeModeSetting.system,
      themeColorName: _resolveThemeColor(
        prefs.getString('themeColor'),
        themeColorOptions,
      ),
      themeColorOptions: themeColorOptions,
      alloyGrades: alloyGrades,
      weightUnit:
          WeightUnit.values.asNameMap()[prefs.getString('weightUnit')] ??
          WeightUnit.kg,
      weightDisplayMode:
          WeightDisplayMode.values.asNameMap()[prefs
              .getString('weightDisplayMode')] ??
          WeightDisplayMode.auto,
      animationsEnabled: prefs.getBool('animationsEnabled') ?? true,
      hapticsEnabled: prefs.getBool('hapticsEnabled') ?? true,
      seqSteps: _parseSeqSteps(prefs, volume),
      schemes: _parseSchemes(prefs),
      currentSchemeName: prefs.getString('currentSchemeName'),
    );
  }

  static AlloyGrade? _gradeOf(List<AlloyGrade> grades, String name) {
    for (final g in grades) {
      if (g.name == name) return g;
    }
    return null;
  }

  /// 显示精度：优先读取新键，兼容旧版整数取整设置。
  static double _parseDisplayPrecision(SharedPreferences prefs) {
    final raw = prefs.get('displayPrecision');
    if (raw is num && raw.isFinite && raw > 0) return raw.toDouble();
    final legacy = prefs.getInt('displayRounding');
    if (legacy != null && legacy > 0) return legacy.toDouble();
    return 1;
  }

  static String _resolveThemeColor(
    String? saved,
    List<ThemeColorOption> options,
  ) {
    if (saved != null && options.any((o) => o.name == saved)) {
      return saved;
    }
    return options.first.name;
  }

  /// 读取主题色列表；旧版本没有该键时回退到内置 8 色。
  static List<ThemeColorOption> _parseThemeColors(SharedPreferences prefs) {
    final raw = prefs.getString('themeColorOptions');
    if (raw != null && raw.isNotEmpty) {
      try {
        final decoded = jsonDecode(raw);
        if (decoded is List) {
          final list = <ThemeColorOption>[];
          for (final e in decoded) {
            final option = ThemeColorOption.fromJson(e);
            if (option != null) list.add(option);
          }
          if (list.isNotEmpty) return list;
        }
      } catch (_) {
        // 数据损坏时回退内置色。
      }
    }
    return List.of(kThemeColorOptions);
  }

  static List<StepSnapshot> _parseSeqSteps(
    SharedPreferences prefs,
    double volume,
  ) {
    // 新格式：卡片 JSON 数组（携带形状与全部尺寸）。
    final raw = prefs.getString('seqSteps');
    if (raw != null && raw.isNotEmpty) {
      try {
        final decoded = jsonDecode(raw);
        if (decoded is List) {
          final result = <StepSnapshot>[];
          for (final e in decoded) {
            final step = StepSnapshot.fromJson(e);
            if (step != null) result.add(step);
          }
          return result;
        }
      } catch (_) {
        // 数据损坏时回退到旧格式。
      }
    }

    // 旧格式：seqStepShapes（square/round）+ seqStepAreas（截面积）。
    final shapes = prefs.getStringList('seqStepShapes') ?? const [];
    final areas = prefs.getStringList('seqStepAreas') ?? const [];
    if (shapes.isEmpty || shapes.length != areas.length || volume <= 0) {
      return const [];
    }
    final result = <StepSnapshot>[];
    for (var i = 0; i < shapes.length; i++) {
      final a = double.tryParse(areas[i]);
      if (a == null || !a.isFinite || a <= 0) continue;
      final isSquare = shapes[i] != 'round';
      result.add(
        StepSnapshot(
          shape: isSquare ? StepShape.square : StepShape.round,
          values: [BaseParams.areaToSide(a, isSquare), volume / a],
          modOrder: const [0, 1],
        ),
      );
    }
    return result;
  }

  static List<CalculationScheme> _parseSchemes(SharedPreferences prefs) {
    final raw = prefs.getString('schemes');
    if (raw == null || raw.isEmpty) return const [];
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! List) return const [];
      final result = <CalculationScheme>[];
      for (final e in decoded) {
        if (e is! Map) continue;
        final scheme = CalculationScheme.fromJson(
          Map<String, Object?>.from(e),
        );
        if (scheme != null) result.add(scheme);
      }
      return result;
    } catch (_) {
      // 数据损坏时忽略，不影响正常使用。
      return const [];
    }
  }

  // ---- 写入 ----

  void saveBase(BaseParams base) {
    _save('baseWeight', base.weight);
    _save('baseSide', base.sideOrDiameter);
    _save('baseLength', base.length);
    _save('baseShape', base.shapeType.name);
    _save('modOrder', [for (final t in base.modOrder) t.name]);
  }

  void saveSettings(AppSettings s) {
    _save('sliderStep', s.sliderStep);
    _save('displayPrecision', s.displayPrecision);
    // 兼容旧版本：继续写整数取整键，便于回退旧代码时正常读取。
    _save('displayRounding', s.displayPrecision >= 1 ? s.displayPrecision.round() : 1);
    _save('deformationMode', s.deformationMode.name);
    _save('aspectRatioMode', s.aspectRatioMode.name);
    _save('density', s.density);
    _save('alloyGrade', s.alloyGradeName);
    _save('themeMode', s.themeMode.name);
    _save('themeColor', s.themeColorName);
    _save(
      'themeColorOptions',
      jsonEncode([for (final o in s.themeColorOptions) o.toJson()]),
    );
    _save('weightUnit', s.weightUnit.name);
    _save('weightDisplayMode', s.weightDisplayMode.name);
    _save('animationsEnabled', s.animationsEnabled);
    _save('hapticsEnabled', s.hapticsEnabled);
    _save('alloyGrades', [
      for (final g in s.alloyGrades) '${g.name}|${g.density}',
    ]);
  }

  void saveSeqSteps(SequenceController seq) {
    _save(
      'seqSteps',
      jsonEncode([for (final s in seq.snapshot()) s.toJson()]),
    );
  }

  void saveSchemes(List<CalculationScheme> schemes) {
    _save('schemes', jsonEncode([for (final s in schemes) s.toJson()]));
  }

  void saveCurrentSchemeName(String? name) {
    if (name == null) {
      _remove('currentSchemeName');
    } else {
      _save('currentSchemeName', name);
    }
  }

  Future<void> _remove(String key) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove(key);
    } catch (_) {
      // 忽略。
    }
  }

  Future<void> _save(String key, dynamic value) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      if (value is double) {
        await prefs.setDouble(key, value);
      } else if (value is int) {
        await prefs.setInt(key, value);
      } else if (value is bool) {
        await prefs.setBool(key, value);
      } else if (value is String) {
        await prefs.setString(key, value);
      } else if (value is List<String>) {
        await prefs.setStringList(key, value);
      }
    } catch (_) {
      // 持久化失败不应影响正常使用。
    }
  }
}
