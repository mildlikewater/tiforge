import 'package:flutter_test/flutter_test.dart';
import 'package:tiforge/models/forging_provider.dart';

void main() {
  group('ForgingProvider 被动参数计算', () {
    test('重量为被动参数时由边长/长度/密度推导', () {
      final p = ForgingProvider();
      p.setSideOrDiameter(600);
      p.setLength(1000);
      // 输入顺序: side, length -> weight 被动
      expect(p.weight, closeTo(600 * 600 * 1000 * 4.51 * 1e-6, 1e-6));
    });

    test('边长为被动参数时由重量/长度/密度推导', () {
      final p = ForgingProvider();
      p.setWeight(600 * 600 * 1000 * 4.51 * 1e-6);
      p.setLength(1000);
      // 输入顺序: weight, length -> side 被动
      expect(p.sideOrDiameter, closeTo(600, 1e-3));
    });
  });

  group('卡片计算边界', () {
    test('毛坯边长超出上限时, 镦粗 K 值不小于 1', () {
      final p = ForgingProvider();
      p.setSideOrDiameter(900); // 超过默认上限 800
      p.setLength(1000);
      expect(p.card1IsUpsetting, isTrue);
      expect(p.card1K, greaterThanOrEqualTo(1.0));
      expect(p.card2K, greaterThanOrEqualTo(1.0));
      expect(p.card1Length, greaterThan(0));
    });

    test('毛坯边长低于下限时, 拔长 K 值不小于 1', () {
      final p = ForgingProvider();
      p.setSideOrDiameter(200); // 低于默认下限 500
      p.setLength(1000);
      p.setUpsetFirst(false); // 先拔长
      expect(p.card1IsUpsetting, isFalse);
      expect(p.card1K, greaterThanOrEqualTo(1.0));
      expect(p.card2K, greaterThanOrEqualTo(1.0));
      expect(p.card1Length, greaterThan(0));
    });

    test('镦粗卡片长度滑块上限不超过毛坯长度', () {
      final p = ForgingProvider();
      p.setSideOrDiameter(600);
      p.setLength(1000);
      expect(p.card1LengthMax, lessThanOrEqualTo(1000.0 + 1e-9));
      expect(p.card1LengthMin, greaterThan(0));
      expect(p.card1LengthMin, lessThan(p.card1LengthMax));
    });

    test('拔长卡片长度滑块下限不低于毛坯长度', () {
      final p = ForgingProvider();
      p.setSideOrDiameter(600);
      p.setLength(1000);
      p.setUpsetFirst(false);
      expect(p.card1LengthMin, greaterThanOrEqualTo(1000.0 - 1e-9));
      expect(p.card1LengthMax, greaterThan(p.card1LengthMin));
    });

    test('切换卡片形状保留手动调整的 K 值', () {
      final p = ForgingProvider();
      p.setSideOrDiameter(600);
      p.setLength(1000);
      p.setCard1SideOrDiameter(700); // K = 490000/360000 ≈ 1.361
      final kBefore = p.card1K;
      final areaBefore = p.card1Area;

      p.setCard1ShapeType(ShapeType.round);

      expect(p.card1Area, closeTo(areaBefore, 1e-6));
      expect(p.card1K, closeTo(kBefore, 1e-9));
    });

    test('手动输入边长被钳制在有效范围内', () {
      final p = ForgingProvider();
      p.setSideOrDiameter(600);
      p.setLength(1000);
      // 镦粗时有效下限为毛坯边长 600
      p.setCard1SideOrDiameter(100);
      expect(p.card1SideOrDiameter, greaterThanOrEqualTo(600.0 - 1e-9));
      expect(p.card1K, greaterThanOrEqualTo(1.0));
    });
  });

  group('多道次镦拔序列', () {
    test('两墩两拔生成4步且K值不小于1、体积守恒', () {
      final p = ForgingProvider();
      p.setSideOrDiameter(600);
      p.setLength(1000);
      p.setProcessMode(ProcessMode.doublePass);

      expect(p.sequenceStepCount, 4);
      expect(p.sequenceSteps.length, 4);
      expect(p.sequenceSteps[0].isUpsetting, isTrue);
      expect(p.sequenceSteps[1].isUpsetting, isFalse);
      for (final s in p.sequenceSteps) {
        expect(s.k, greaterThanOrEqualTo(1.0));
        expect(s.area * s.length, closeTo(p.volume, 1e-6));
      }
    });

    test('三墩三拔生成6步，先拔时交替', () {
      final p = ForgingProvider();
      p.setSideOrDiameter(600);
      p.setLength(1000);
      p.setUpsetFirst(false);
      p.setProcessMode(ProcessMode.triplePass);

      expect(p.sequenceStepCount, 6);
      expect(p.sequenceSteps[0].isUpsetting, isFalse);
      expect(p.sequenceSteps[1].isUpsetting, isTrue);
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
      expect(p.sequenceSteps[1].k, greaterThanOrEqualTo(1.0));
      expect(p.sequenceSteps[2].k, greaterThanOrEqualTo(1.0));
    });

    test('毛坯参数变化后序列自动重算', () {
      final p = ForgingProvider();
      p.setSideOrDiameter(400);
      p.setLength(1000);
      p.setProcessMode(ProcessMode.doublePass);

      final before = p.sequenceStepSide(0);
      p.setSideOrDiameter(500);
      expect(p.sequenceStepSide(0), isNot(closeTo(before, 1e-9)));
    });
  });
}
