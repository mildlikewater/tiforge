import 'dart:math' as math;
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:tiforge/models/forging_provider.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  group('被动参数计算', () {
    test('重量为被动参数时由边长/长度/密度推导', () {
      final p = ForgingProvider();
      p.setSideOrDiameter(600);
      p.setLength(1000);
      expect(p.weight, closeTo(600 * 600 * 1000 * 4.51 * 1e-6, 1e-6));
    });

    test('边长为被动参数时由重量/长度/密度推导', () {
      final p = ForgingProvider();
      p.setWeight(600 * 600 * 1000 * 4.51 * 1e-6);
      p.setLength(1000);
      expect(p.sideOrDiameter, closeTo(600, 1e-3));
    });
  });

  group('镦拔卡片', () {
    test('输入毛坯后默认 0 张卡片', () {
      final p = ForgingProvider();
      expect(p.sequenceSteps, isEmpty);
      p.setSideOrDiameter(600);
      p.setLength(1000);
      expect(p.sequenceSteps, isEmpty);
    });

    test('新增卡片默认复制上一张（第一张复制毛坯）', () {
      final p = ForgingProvider();
      p.setSideOrDiameter(600);
      p.setLength(1000);
      expect(p.hasBaseValues, isTrue);

      p.addSequenceStep();
      expect(p.sequenceStepCount, 1);
      final s0 = p.sequenceSteps[0];
      expect(s0.area, closeTo(p.baseArea, 1e-9));
      expect(s0.length, closeTo(p.volume / s0.area, 1e-9));
      expect(p.sequenceStepLabel(0), '-');
      expect(p.sequenceStepDeformation(0), 0);

      p.addSequenceStep();
      expect(p.sequenceStepCount, 2);
      expect(p.sequenceSteps[1].area, closeTo(s0.area, 1e-9));
      expect(p.sequenceStepLabel(1), '-');
    });

    test('修改边长自动判断镦/拔并计算变形量', () {
      final p = ForgingProvider();
      p.setSideOrDiameter(600);
      p.setLength(1000);
      p.addSequenceStep();

      p.setSequenceStepSide(0, 700); // 面积变大 → 镦
      expect(p.sequenceStepLabel(0), '镦');
      expect(
        p.sequenceStepDeformation(0),
        closeTo((360000 - 490000) / 360000, 1e-9),
      );

      p.setSequenceStepSide(0, 500); // 面积变小 → 拔
      expect(p.sequenceStepLabel(0), '拔');
      expect(
        p.sequenceStepDeformation(0),
        closeTo((360000 - 250000) / 360000, 1e-9),
      );
    });

    test('后续卡片按原有面积比例级联', () {
      final p = ForgingProvider();
      p.setSideOrDiameter(600);
      p.setLength(1000);
      p.addSequenceStep();
      p.setSequenceStepSide(0, 850); // 卡1: 722500
      p.addSequenceStep();
      p.setSequenceStepSide(1, 500); // 卡2: 250000
      p.addSequenceStep(); // 卡3: 复制卡2

      final ratio = 250000 / 722500;
      p.setSequenceStepSide(0, 700); // 卡1 → 490000
      expect(p.sequenceSteps[1].area, closeTo(490000 * ratio, 1e-6));
      expect(p.sequenceSteps[2].area, closeTo(p.sequenceSteps[1].area, 1e-6));
      expect(p.sequenceStepLabel(0), '镦');
      expect(p.sequenceStepLabel(1), '拔');
      expect(p.sequenceStepLabel(2), '-');
    });

    test('修改长度推导面积并级联', () {
      final p = ForgingProvider();
      p.setSideOrDiameter(600);
      p.setLength(1000);
      p.addSequenceStep();
      p.addSequenceStep();

      p.setSequenceStepLength(0, 2000);
      expect(p.sequenceSteps[0].area, closeTo(p.volume / 2000, 1e-9));
      expect(p.sequenceSteps[1].area, closeTo(p.sequenceSteps[0].area, 1e-9));
      expect(p.sequenceSteps[0].length, closeTo(2000, 1e-9));
    });

    test('所有卡片体积守恒', () {
      final p = ForgingProvider();
      p.setSideOrDiameter(600);
      p.setLength(1000);
      for (var i = 0; i < 4; i++) {
        p.addSequenceStep();
        if (i.isEven) {
          p.setSequenceStepSide(i, 800 + i * 20);
        } else {
          p.setSequenceStepLength(i, 1200 + i * 100);
        }
      }
      for (final s in p.sequenceSteps) {
        expect(s.area * s.length, closeTo(p.volume, 1e-6));
      }
    });

    test('非法输入被忽略，不产生除以0', () {
      final p = ForgingProvider();
      p.setSideOrDiameter(600);
      p.setLength(1000);
      p.addSequenceStep();
      final areaBefore = p.sequenceSteps[0].area;

      p.setSequenceStepSide(0, -5);
      p.setSequenceStepSide(0, 0);
      p.setSequenceStepSide(0, double.nan);
      p.setSequenceStepLength(0, 0);
      p.setSequenceStepLength(0, -1);
      expect(p.sequenceSteps[0].area, closeTo(areaBefore, 1e-9));
      expect(p.sequenceSteps[0].length.isFinite, isTrue);
    });

    test('顶部输入保持原值，卡片按取整规则取整', () {
      final p = ForgingProvider();
      p.setDisplayRounding(5);
      p.setSideOrDiameter(607);
      p.setLength(1003);
      expect(p.sideOrDiameter, 607);
      expect(p.length, 1003);

      p.addSequenceStep();
      expect(p.sequenceStepSide(0), 605); // 卡片边长 607 → 605
      expect(p.sequenceStepLength(0), 1005); // 卡片长度 1003 → 1005
    });

    test('卡片编辑输入按取整规则取整', () {
      final p = ForgingProvider();
      p.setDisplayRounding(5);
      p.setSideOrDiameter(600);
      p.setLength(1000);
      p.addSequenceStep();

      p.setSequenceStepSide(0, 607);
      expect(p.sequenceStepSide(0), 605);
      p.setSequenceStepLength(0, 1003);
      expect(p.sequenceStepLength(0), 1005);
    });

    test('删除卡片后可删到 0 张', () {
      final p = ForgingProvider();
      p.setSideOrDiameter(600);
      p.setLength(1000);
      p.addSequenceStep();
      p.addSequenceStep();
      p.addSequenceStep();

      p.removeSequenceStep(1);
      expect(p.sequenceStepCount, 2);
      p.removeSequenceStep(0);
      p.removeSequenceStep(0);
      expect(p.sequenceSteps, isEmpty);
    });

    test('删除中间卡片后相对关系按新上一张计算', () {
      final p = ForgingProvider();
      p.setSideOrDiameter(600);
      p.setLength(1000);
      p.addSequenceStep();
      p.setSequenceStepSide(0, 850); // 722500 镦
      p.addSequenceStep();
      p.setSequenceStepSide(1, 500); // 250000 拔

      p.removeSequenceStep(0);
      expect(p.sequenceStepCount, 1);
      expect(p.sequenceStepLabel(0), '拔');
      expect(
        p.sequenceStepDeformation(0),
        closeTo((360000 - 250000) / 360000, 1e-9),
      );
    });

    test('方/圆切换保持面积不变', () {
      final p = ForgingProvider();
      p.setSideOrDiameter(600);
      p.setLength(1000);
      p.addSequenceStep();

      final areaBefore = p.sequenceSteps[0].area;
      final sideBefore = p.sequenceStepSide(0);
      p.setSequenceStepShape(0, ShapeType.round);
      expect(p.sequenceStepIsSquare(0), isFalse);
      expect(p.sequenceSteps[0].area, closeTo(areaBefore, 1e-9));
      // 同面积的圆直径大于方形边长
      expect(p.sequenceStepSide(0), greaterThan(sideBefore));
    });

    test('毛坯变化按比例级联', () {
      final p = ForgingProvider();
      p.setSideOrDiameter(600);
      p.setLength(1000);
      p.addSequenceStep();
      p.setSequenceStepSide(0, 850); // 722500，比例 = 722500/360000

      final ratio = p.sequenceSteps[0].area / p.baseArea;
      p.setSideOrDiameter(500);
      expect(p.sequenceSteps[0].area, closeTo(p.baseArea * ratio, 1e-6));
      expect(p.sequenceStepLabel(0), '镦');
    });
  });

  group('牌号管理', () {
    test('默认牌号列表符合要求', () {
      final p = ForgingProvider();
      expect(p.alloyGrades.map((g) => g.name).toList(), [
        'TA1',
        'TA2',
        'TA16',
        'TA18',
        'TA22',
        'TA31',
        'TB9',
        'TC4',
        'TC6',
        'TC11',
        'TC18',
      ]);
    });

    test('添加/修改/删除牌号', () {
      final p = ForgingProvider();
      p.addAlloyGrade('TC19', 4.62);
      expect(p.alloyGrades.any((g) => g.name == 'TC19'), isTrue);

      p.updateAlloyGrade('TC19', 'TC19改', 4.60);
      expect(
        p.alloyGrades.any((g) => g.name == 'TC19改' && g.density == 4.60),
        isTrue,
      );

      p.removeAlloyGrade('TC19改');
      expect(p.alloyGrades.any((g) => g.name == 'TC19改'), isFalse);
    });
  });

  group('主题设置', () {
    test('默认跟随系统并使用蓝色主题色', () {
      final p = ForgingProvider();
      expect(p.themeModeSetting, ThemeModeSetting.system);
      expect(p.themeColorName, '蓝色');
    });

    test('切换主题模式与主题色', () {
      final p = ForgingProvider();
      p.setThemeModeSetting(ThemeModeSetting.dark);
      expect(p.themeModeSetting, ThemeModeSetting.dark);
      p.setThemeModeSetting(ThemeModeSetting.light);
      expect(p.themeModeSetting, ThemeModeSetting.light);

      p.setThemeColor('橙色');
      expect(p.themeColorName, '橙色');
      // 无效主题色被忽略
      p.setThemeColor('不存在的颜色');
      expect(p.themeColorName, '橙色');
    });
  });

  group('持久化', () {
    test('设置、输入与计算卡片在重新加载后恢复', () async {
      SharedPreferences.setMockInitialValues({
        'sliderStep': 10,
        'displayRounding': 5,
        'deformationMode': 'forgingConvention',
        'aspectRatioMode': 'sideLength',
        'density': 4.43,
        'alloyGrade': 'TC4',
        'weightUnit': 'g',
        'themeMode': 'dark',
        'themeColor': '红色',
        'baseWeight': 996.75,
        'baseSide': 500.0,
        'baseLength': 900.0,
        'baseShape': 'square',
        'modOrder': ['side', 'length', 'weight'],
        'seqStepShapes': ['square', 'round', 'square', 'round'],
        'seqStepAreas': ['250000', '400000', '200000', '150000'],
        'alloyGrades': ['TA1|4.51', 'TC4|4.43', '新牌号|4.66'],
      });

      final p = ForgingProvider();
      await p.loadSettings();

      expect(p.sliderStep, 10);
      expect(p.displayRounding, 5);
      expect(p.deformationMode, DeformationMode.forgingConvention);
      expect(p.aspectRatioMode, AspectRatioMode.sideLength);
      expect(p.density, 4.43);
      expect(p.alloyGradeName, 'TC4');
      expect(p.weightUnit, WeightUnit.g);
      expect(p.themeModeSetting, ThemeModeSetting.dark);
      expect(p.themeColorName, '红色');
      expect(p.sideOrDiameter, 500);
      expect(p.length, 900);
      expect(p.weight, closeTo(996.75, 1e-6));
      expect(p.isSquare, isTrue);
      expect(p.sequenceStepCount, 4);
      expect(p.sequenceStepIsSquare(0), isTrue);
      expect(p.sequenceStepIsSquare(1), isFalse);
      for (final s in p.sequenceSteps) {
        expect(s.area * s.length, closeTo(p.volume, 1e-6));
      }
      expect(p.alloyGrades.length, 3);
    });

    test('无卡片数据时加载为空', () async {
      SharedPreferences.setMockInitialValues({
        'baseWeight': 996.75,
        'baseSide': 500.0,
        'baseLength': 900.0,
      });
      final p = ForgingProvider();
      await p.loadSettings();
      expect(p.sequenceSteps, isEmpty);
    });
  });

  group('高径比', () {
    test('圆柱高径比 = 长度/直径', () {
      final p = ForgingProvider();
      p.setShapeType(ShapeType.round);
      p.setSideOrDiameter(100);
      p.setLength(250);
      p.addSequenceStep();
      expect(p.sequenceStepAspectRatio(0), closeTo(250 / 100, 1e-6));
    });

    test('方坯高径比 = 长度/等效直径（同面积圆的直径）', () {
      final p = ForgingProvider();
      p.setSideOrDiameter(600);
      p.setLength(1000);
      p.addSequenceStep();
      final eqD = 2 * math.sqrt(360000 / math.pi);
      expect(p.sequenceStepAspectRatio(0), closeTo(1000 / eqD, 1e-6));
    });

    test('高径比随卡片变形更新', () {
      final p = ForgingProvider();
      p.setSideOrDiameter(600);
      p.setLength(1000);
      p.addSequenceStep();
      final before = p.sequenceStepAspectRatio(0);
      p.setSequenceStepSide(0, 700);
      expect(p.sequenceStepAspectRatio(0), isNot(closeTo(before, 1e-6)));
      expect(p.sequenceStepAspectRatio(0).isFinite, isTrue);
    });
  });

  group('撤销/重做', () {
    test('撤销/重做序列编辑', () {
      final p = ForgingProvider();
      p.setSideOrDiameter(600);
      p.setLength(1000);
      p.addSequenceStep();
      expect(p.sequenceStepCount, 1);
      expect(p.sequenceStepSide(0), 600);

      p.setSequenceStepSide(0, 700);
      expect(p.sequenceStepSide(0), 700);

      p.undo();
      expect(p.sequenceStepSide(0), 600);

      p.undo(); // 撤销新增卡片
      expect(p.sequenceStepCount, 0);

      p.redo();
      expect(p.sequenceStepCount, 1);
      expect(p.sequenceStepSide(0), 600);

      p.redo();
      expect(p.sequenceStepSide(0), 700);
    });

    test('撤销毛坯修改恢复被动参数', () {
      final p = ForgingProvider();
      p.setSideOrDiameter(600);
      p.setLength(1000); // 重量为被动参数
      final w0 = p.weight;
      p.setSideOrDiameter(500); // 重量重算
      expect(p.weight, isNot(closeTo(w0, 1e-9)));
      p.undo();
      expect(p.sideOrDiameter, 600);
      expect(p.weight, closeTo(w0, 1e-9));
    });

    test('撤销恢复牌号与密度', () {
      final p = ForgingProvider();
      p.setAlloyGrade(kDefaultAlloyGrades.firstWhere((g) => g.name == 'TC4'));
      final d0 = p.density;
      p.setAlloyGrade(kDefaultAlloyGrades.firstWhere((g) => g.name == 'TC18'));
      expect(p.density, isNot(closeTo(d0, 1e-9)));
      p.undo();
      expect(p.alloyGradeName, 'TC4');
      expect(p.density, closeTo(d0, 1e-9));
    });

    test('新操作清空重做栈', () {
      final p = ForgingProvider();
      p.setSideOrDiameter(600);
      p.setLength(1000);
      expect(p.canUndo, isTrue);
      p.undo();
      expect(p.canRedo, isTrue);
      p.setLength(900); // 新操作
      expect(p.canRedo, isFalse);
      expect(p.canUndo, isTrue);
    });

    test('不同参数的连续修改各自成步', () {
      final p = ForgingProvider();
      p.setSideOrDiameter(600);
      p.setLength(1000);
      p.setSideOrDiameter(500);
      p.undo();
      expect(p.sideOrDiameter, 600); // 只回退边长，长度保持 1000
      expect(p.length, 1000);
      p.undo();
      expect(p.length, 0);
    });
  });

  group('变形量计算方式设置', () {
    test('默认截面变化率：镦粗显示面积变化率 44%', () {
      final p = ForgingProvider();
      p.setSideOrDiameter(150);
      p.setLength(300);
      p.addSequenceStep();
      p.setSequenceStepSide(0, 180);
      // (22500 − 32400) / 22500 = −44%
      expect(
        p.sequenceStepDeformation(0),
        closeTo((22500 - 32400) / 22500, 1e-9),
      );
    });

    test('锻造惯例：镦粗按高度压缩率 30.6%', () {
      final p = ForgingProvider();
      p.setSideOrDiameter(150);
      p.setLength(300);
      p.addSequenceStep();
      p.setSequenceStepSide(0, 180);
      p.setDeformationMode(DeformationMode.forgingConvention);
      // 高度压缩率 = (300 − 208.33) / 300 ≈ 30.56%
      final l = p.sequenceSteps[0].length;
      expect(
        p.sequenceStepDeformation(0).abs(),
        closeTo((300 - l) / 300, 1e-6),
      );
      expect(
        p.sequenceStepDeformation(0),
        closeTo((22500 - 32400) / 32400, 1e-9),
      );
    });

    test('锻造惯例：拔长保持截面收缩率不变', () {
      final p = ForgingProvider();
      p.setSideOrDiameter(600);
      p.setLength(1000);
      p.addSequenceStep();
      p.setSequenceStepSide(0, 500);
      p.setDeformationMode(DeformationMode.forgingConvention);
      expect(
        p.sequenceStepDeformation(0),
        closeTo((360000 - 250000) / 360000, 1e-9),
      );
    });
  });

  group('高径比分母设置', () {
    test('默认等效直径', () {
      final p = ForgingProvider();
      p.setSideOrDiameter(150);
      p.setLength(300);
      p.addSequenceStep();
      p.setSequenceStepSide(0, 180);
      final eqD = 2 * math.sqrt(32400 / math.pi);
      expect(
        p.sequenceStepAspectRatio(0),
        closeTo(p.sequenceSteps[0].length / eqD, 1e-9),
      );
    });

    test('方坯选边长时用长度÷边长', () {
      final p = ForgingProvider();
      p.setSideOrDiameter(150);
      p.setLength(300);
      p.addSequenceStep();
      p.setSequenceStepSide(0, 180);
      p.setAspectRatioMode(AspectRatioMode.sideLength);
      expect(
        p.sequenceStepAspectRatio(0),
        closeTo(p.sequenceSteps[0].length / 180, 1e-9),
      );
    });

    test('圆柱不受分母设置影响', () {
      final p = ForgingProvider();
      p.setSideOrDiameter(150);
      p.setLength(300);
      p.addSequenceStep();
      p.setSequenceStepShape(0, ShapeType.round);
      final byDiameter = p.sequenceStepAspectRatio(0);
      p.setAspectRatioMode(AspectRatioMode.sideLength);
      expect(p.sequenceStepAspectRatio(0), closeTo(byDiameter, 1e-9));
    });
  });

  group('计算方案', () {
    test('保存当前为新方案并自动命名、成为当前方案', () {
      final p = ForgingProvider();
      p.setSideOrDiameter(600);
      p.setLength(1000);
      p.saveCurrentAsNewScheme();
      expect(p.schemes.length, 1);
      expect(p.schemes.first.name, '方案 1');
      expect(p.currentSchemeName, '方案 1');
      expect(p.schemes.first.sideOrDiameter, 600);
      expect(p.schemes.first.weight, closeTo(1623.6, 1e-6));
    });

    test('编辑实时写回当前方案', () {
      final p = ForgingProvider();
      p.setSideOrDiameter(600);
      p.setLength(1000);
      p.saveCurrentAsNewScheme();
      p.setSideOrDiameter(500);
      expect(p.schemes.first.sideOrDiameter, 500);
      expect(p.schemes.first.weight, closeTo(1127.5, 1e-6));
    });

    test('载入方案恢复毛坯/序列并可撤销', () {
      final p = ForgingProvider();
      p.setSideOrDiameter(600);
      p.setLength(1000);
      p.addSequenceStep();
      p.setSequenceStepSide(0, 700);
      p.saveCurrentAsNewScheme(); // 方案 1：边长 600、卡 700
      p.saveCurrentAsNewScheme(); // 方案 2：相同内容，当前=方案 2
      p.setSequenceStepSide(0, 300); // 方案 2 实时写回为 300

      p.loadScheme('方案 1');
      expect(p.sideOrDiameter, 600);
      expect(p.sequenceStepSide(0), 700);
      expect(p.currentSchemeName, '方案 1');

      p.undo(); // 撤销载入
      expect(p.sequenceStepSide(0), 300);
      expect(p.currentSchemeName, '方案 2');
    });

    test('新建空白方案清空工作区并切换', () {
      final p = ForgingProvider();
      p.setSideOrDiameter(600);
      p.setLength(1000);
      p.createBlankScheme();
      expect(p.schemes.length, 1);
      expect(p.schemes.first.name, '方案 1');
      expect(p.schemes.first.sideOrDiameter, 0);
      expect(p.hasBaseValues, isFalse);
      expect(p.sequenceStepCount, 0);
      expect(p.currentSchemeName, '方案 1');
    });

    test('重命名/另存为/删除', () {
      final p = ForgingProvider();
      p.setSideOrDiameter(600);
      p.setLength(1000);
      p.saveCurrentAsNewScheme(); // 方案 1（当前）

      p.renameScheme('方案 1', 'TA1 大坯');
      expect(p.schemes.first.name, 'TA1 大坯');
      expect(p.currentSchemeName, 'TA1 大坯');

      p.duplicateScheme('TA1 大坯'); // 复制（"方案 1"已被改名，编号从 1 重新计）
      expect(p.schemes.length, 2);
      expect(p.schemes[1].name, '方案 1');
      expect(p.schemes[1].sideOrDiameter, 600);
      expect(p.currentSchemeName, 'TA1 大坯'); // 复制不影响当前

      p.deleteScheme('方案 1');
      expect(p.schemes.length, 1);
      p.deleteScheme('TA1 大坯');
      expect(p.schemes, isEmpty);
      expect(p.currentSchemeName, isNull);
    });

    test('空名与重名重命名被忽略', () {
      final p = ForgingProvider();
      p.setSideOrDiameter(600);
      p.setLength(1000);
      p.saveCurrentAsNewScheme();
      p.renameScheme('方案 1', '   ');
      expect(p.schemes.first.name, '方案 1');
      p.renameScheme('方案 1', '方案 1');
      expect(p.schemes.first.name, '方案 1');
    });

    test('方案持久化：保存后重新加载仍存在', () async {
      final p = ForgingProvider();
      p.setSideOrDiameter(600);
      p.setLength(1000);
      p.addSequenceStep();
      p.saveCurrentAsNewScheme();
      await p.loadSettings(); // 重新加载
      expect(p.schemes.length, 1);
      expect(p.schemes.first.name, '方案 1');
      expect(p.schemes.first.sideOrDiameter, 600);
      expect(p.schemes.first.steps.length, 1);
      expect(p.currentSchemeName, isNull); // 重启后无当前方案
    });

    test('牌号已删除时载入回退自定义密度', () {
      final p = ForgingProvider();
      p.setSideOrDiameter(600);
      p.setLength(1000);
      p.saveCurrentAsNewScheme(); // 方案 1（TA1 / 4.51）
      p.removeAlloyGrade('TA1');
      p.loadScheme('方案 1');
      expect(p.isCustomGrade, isTrue);
      expect(p.density, closeTo(4.51, 1e-9));
    });
  });
}
