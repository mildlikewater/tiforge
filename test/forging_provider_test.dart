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
      p.setAutoBounds(false);
      p.setSideOrDiameter(600);
      p.setLength(1000);
      expect(p.weight, closeTo(600 * 600 * 1000 * 4.51 * 1e-6, 1e-6));
    });

    test('边长为被动参数时由重量/长度/密度推导', () {
      final p = ForgingProvider();
      p.setAutoBounds(false);
      p.setWeight(600 * 600 * 1000 * 4.51 * 1e-6);
      p.setLength(1000);
      expect(p.sideOrDiameter, closeTo(600, 1e-3));
    });
  });

  group('自动极值', () {
    test('开启自动时根据毛坯边长计算最小/最大', () {
      final p = ForgingProvider();
      p.setAutoBounds(false);
      p.setSideOrDiameter(600);
      p.setAutoBounds(true);
      expect(p.minSideOrDiameter, 380);
      expect(p.maxSideOrDiameter, 950);
    });

    test('新初始值触发重新计算', () {
      final p = ForgingProvider();
      p.setSideOrDiameter(600);
      expect(p.maxSideOrDiameter, 950);
      p.setSideOrDiameter(800);
      expect(p.maxSideOrDiameter, 1260);
    });

    test('关闭自动后手动设置不再被覆盖', () {
      final p = ForgingProvider();
      p.setAutoBounds(false);
      p.setSideOrDiameter(600);
      p.setMaxSideOrDiameter(800);
      p.setSideOrDiameter(700);
      expect(p.maxSideOrDiameter, 800);
    });
  });

  group('镦拔序列', () {
    test('单次镦拔生成2步且K值不小于1、体积守恒', () {
      final p = ForgingProvider();
      p.setSideOrDiameter(600);
      p.setLength(1000);

      expect(p.sequenceStepCount, 2);
      expect(p.sequenceSteps.length, 2);
      expect(p.sequenceSteps[0].isUpsetting, isTrue);
      expect(p.sequenceSteps[1].isUpsetting, isFalse);
      for (final s in p.sequenceSteps) {
        expect(s.k, greaterThanOrEqualTo(1.0));
        expect(s.area * s.length, closeTo(p.volume, 1e-6));
      }
    });

    test('两墩两拔4步、三墩三拔6步且工序交替', () {
      final p = ForgingProvider();
      p.setSideOrDiameter(600);
      p.setLength(1000);

      p.setProcessMode(ProcessMode.doublePass);
      expect(p.sequenceStepCount, 4);
      expect(p.sequenceSteps[1].isUpsetting, isFalse);

      p.setProcessMode(ProcessMode.triplePass);
      expect(p.sequenceStepCount, 6);
      expect(p.sequenceSteps[0].isUpsetting, isTrue);
      expect(p.sequenceSteps[1].isUpsetting, isFalse);
    });

    test('毛坯超出手动边界时K值仍不小于1', () {
      final p = ForgingProvider();
      p.setAutoBounds(false);
      p.setMaxSideOrDiameter(800);
      p.setSideOrDiameter(900);
      p.setLength(1000);

      for (final s in p.sequenceSteps) {
        expect(s.k, greaterThanOrEqualTo(1.0));
      }
    });

    test('调整某一步边长后后续步骤重算', () {
      final p = ForgingProvider();
      p.setSideOrDiameter(600);
      p.setLength(1000);
      p.setProcessMode(ProcessMode.doublePass);

      final before = p.sequenceStepSide(2);
      p.setSequenceStepSide(1, p.sequenceStepSideMin(1));
      expect(p.sequenceStepSide(2), isNot(closeTo(before, 1e-9)));
    });

    test('每步可独立选择方或圆且面积不变', () {
      final p = ForgingProvider();
      p.setSideOrDiameter(600);
      p.setLength(1000);

      final areaBefore = p.sequenceSteps[1].area;
      final sideBefore = p.sequenceStepSide(1);
      p.setSequenceStepShape(1, ShapeType.round);

      expect(p.sequenceStepIsSquare(1), isFalse);
      expect(p.sequenceSteps[1].area, closeTo(areaBefore, 1e-9));
      // 同面积的圆直径大于方形边长
      expect(p.sequenceStepSide(1), greaterThan(sideBefore));
    });
  });

  group('牌号管理', () {
    test('默认牌号列表符合要求', () {
      final p = ForgingProvider();
      expect(
        p.alloyGrades.map((g) => g.name).toList(),
        [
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
        ],
      );
    });

    test('添加/修改/删除牌号', () {
      final p = ForgingProvider();
      p.addAlloyGrade('TC19', 4.62);
      expect(p.alloyGrades.any((g) => g.name == 'TC19'), isTrue);

      p.updateAlloyGrade('TC19', 'TC19改', 4.60);
      expect(
        p.alloyGrades
            .any((g) => g.name == 'TC19改' && g.density == 4.60),
        isTrue,
      );

      p.removeAlloyGrade('TC19改');
      expect(p.alloyGrades.any((g) => g.name == 'TC19改'), isFalse);
    });
  });

  group('持久化', () {
    test('设置与输入在重新加载后恢复', () async {
      SharedPreferences.setMockInitialValues({
        'minSide': 400.0,
        'maxSide': 900.0,
        'sliderStep': 10,
        'displayRounding': 5,
        'kWarningLow': 1.2,
        'kWarningHigh': 3.0,
        'density': 4.43,
        'alloyGrade': 'TC4',
        'weightUnit': 'g',
        'autoBounds': false,
        'upsetFirst': false,
        'processMode': 'doublePass',
        'baseWeight': 996.75,
        'baseSide': 500.0,
        'baseLength': 900.0,
        'baseShape': 'square',
        'modOrder': ['side', 'length', 'weight'],
        'seqStepShapes': ['square', 'round', 'square', 'round'],
        'alloyGrades': ['TA1|4.51', 'TC4|4.43', '新牌号|4.66'],
      });

      final p = ForgingProvider();
      await p.loadSettings();

      expect(p.minSideOrDiameter, 400);
      expect(p.maxSideOrDiameter, 900);
      expect(p.sliderStep, 10);
      expect(p.displayRounding, 5);
      expect(p.kWarningHigh, 3.0);
      expect(p.density, 4.43);
      expect(p.alloyGradeName, 'TC4');
      expect(p.weightUnit, WeightUnit.g);
      expect(p.autoBounds, isFalse);
      expect(p.upsetFirst, isFalse);
      expect(p.processMode, ProcessMode.doublePass);
      expect(p.sideOrDiameter, 500);
      expect(p.length, 900);
      expect(p.weight, closeTo(996.75, 1e-6));
      expect(p.isSquare, isTrue);
      expect(p.sequenceStepCount, 4);
      expect(p.sequenceStepIsSquare(0), isTrue);
      expect(p.sequenceStepIsSquare(1), isFalse);
      expect(p.alloyGrades.length, 3);
    });
  });
}
