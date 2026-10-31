import 'dart:convert';
import 'dart:math' as math;
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:flutter/material.dart' show Color;
import 'package:tiforge/models/forging_provider.dart';
import 'package:tiforge/models/sequence.dart';

/// 方坯/圆坯卡片的边长或直径显示值。
double sideAt(ForgingProvider p, int i) => p.sequenceStepFieldValue(i, 0);

/// 方坯/圆坯卡片的长度显示值。
double lengthAt(ForgingProvider p, int i) => p.sequenceStepFieldValue(i, 1);

StepEditResult setSide(ForgingProvider p, int i, double v) =>
    p.setSequenceStepField(i, 0, v);

StepEditResult setLength(ForgingProvider p, int i, double v) =>
    p.setSequenceStepField(i, 1, v);

double areaAt(ForgingProvider p, int i) => p.sequenceStepArea(i);

double volumeAt(ForgingProvider p, int i) => p.sequenceStepVolume(i);

SquareRoundStep squareStep(ForgingProvider p, int i) =>
    p.sequenceSteps[i] as SquareRoundStep;

PlateStep plateStep(ForgingProvider p, int i) =>
    p.sequenceSteps[i] as PlateStep;

RingStep ringStep(ForgingProvider p, int i) => p.sequenceSteps[i] as RingStep;

SteppedStep steppedStep(ForgingProvider p, int i) =>
    p.sequenceSteps[i] as SteppedStep;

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
      final s0 = squareStep(p, 0);
      expect(s0.area, closeTo(p.baseArea, 1e-9));
      expect(s0.length, closeTo(p.volume / s0.area, 1e-9));
      expect(p.sequenceStepLabel(0), '-');
      expect(p.sequenceStepDeformation(0), 0);

      p.addSequenceStep();
      expect(p.sequenceStepCount, 2);
      expect(squareStep(p, 1).area, closeTo(s0.area, 1e-9));
      expect(p.sequenceStepLabel(1), '-');
    });

    test('修改边长自动判断镦/拔并计算变形量', () {
      final p = ForgingProvider();
      p.setDeformationMode(DeformationMode.areaChange);
      p.setSideOrDiameter(600);
      p.setLength(1000);
      p.addSequenceStep();

      setSide(p, 0, 700); // 面积变大 → 镦
      expect(p.sequenceStepLabel(0), '镦');
      expect(
        p.sequenceStepDeformation(0),
        closeTo((360000 - 490000) / 360000, 1e-9),
      );

      setSide(p, 0, 500); // 面积变小 → 拔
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
      setSide(p, 0, 850); // 卡1: 722500
      p.addSequenceStep();
      setSide(p, 1, 500); // 卡2: 250000
      p.addSequenceStep(); // 卡3: 复制卡2

      final ratio = 250000 / 722500;
      setSide(p, 0, 700); // 卡1 → 490000
      expect(areaAt(p, 1), closeTo(490000 * ratio, 1e-6));
      expect(areaAt(p, 2), closeTo(areaAt(p, 1), 1e-6));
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

      setLength(p, 0, 2000);
      expect(areaAt(p, 0), closeTo(p.volume / 2000, 1e-9));
      expect(areaAt(p, 1), closeTo(areaAt(p, 0), 1e-9));
      expect(squareStep(p, 0).length, closeTo(2000, 1e-9));
    });

    test('所有卡片体积守恒', () {
      final p = ForgingProvider();
      p.setSideOrDiameter(600);
      p.setLength(1000);
      for (var i = 0; i < 4; i++) {
        p.addSequenceStep();
        if (i.isEven) {
          setSide(p, i, 800 + i * 20);
        } else {
          setLength(p, i, 1200 + i * 100);
        }
      }
      for (var i = 0; i < 4; i++) {
        expect(volumeAt(p, i), closeTo(p.volume, 1e-6));
      }
    });

    test('非法输入被忽略，不产生除以0', () {
      final p = ForgingProvider();
      p.setSideOrDiameter(600);
      p.setLength(1000);
      p.addSequenceStep();
      final areaBefore = areaAt(p, 0);

      expect(setSide(p, 0, -5), StepEditResult.invalidValue);
      expect(setSide(p, 0, 0), StepEditResult.invalidValue);
      expect(setSide(p, 0, double.nan), StepEditResult.invalidValue);
      expect(setLength(p, 0, 0), StepEditResult.invalidValue);
      expect(setLength(p, 0, -1), StepEditResult.invalidValue);
      expect(areaAt(p, 0), closeTo(areaBefore, 1e-9));
      expect(squareStep(p, 0).length.isFinite, isTrue);
    });

    test('顶部输入保持原值，卡片按取整规则取整', () {
      final p = ForgingProvider();
      p.setDisplayPrecision(5);
      p.setSideOrDiameter(607);
      p.setLength(1003);
      expect(p.sideOrDiameter, 607);
      expect(p.length, 1003);

      p.addSequenceStep();
      expect(sideAt(p, 0), 605); // 卡片边长 607 → 605
      expect(lengthAt(p, 0), 1005); // 卡片长度 1003 → 1005
    });

    test('卡片编辑输入按取整规则取整', () {
      final p = ForgingProvider();
      p.setDisplayPrecision(5);
      p.setSideOrDiameter(600);
      p.setLength(1000);
      p.addSequenceStep();

      setSide(p, 0, 607);
      expect(sideAt(p, 0), 605);
      setLength(p, 0, 1003);
      expect(lengthAt(p, 0), 1005);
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
      setSide(p, 0, 850); // 722500 镦
      p.addSequenceStep();
      setSide(p, 1, 500); // 250000 拔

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

      final areaBefore = areaAt(p, 0);
      final sideBefore = sideAt(p, 0);
      p.setSequenceStepShape(0, StepShape.round);
      expect(p.sequenceStepShape(0), StepShape.round);
      expect(p.sequenceStepIsSquareRound(0), isTrue);
      expect(areaAt(p, 0), closeTo(areaBefore, 1e-9));
      // 同面积的圆直径大于方形边长
      expect(sideAt(p, 0), greaterThan(sideBefore));
    });

    test('毛坯变化按比例级联', () {
      final p = ForgingProvider();
      p.setSideOrDiameter(600);
      p.setLength(1000);
      p.addSequenceStep();
      setSide(p, 0, 850); // 722500，比例 = 722500/360000

      final ratio = areaAt(p, 0) / p.baseArea;
      p.setSideOrDiameter(500);
      expect(areaAt(p, 0), closeTo(p.baseArea * ratio, 1e-6));
      expect(p.sequenceStepLabel(0), '镦');
    });
  });

  group('成品形状：板坯', () {
    test('切换为板坯后按体积守恒生成，宽:高 = 2:1', () {
      final p = ForgingProvider();
      p.setSideOrDiameter(600);
      p.setLength(1000);
      p.addSequenceStep();
      p.setSequenceStepShape(0, StepShape.plate);

      final s = plateStep(p, 0);
      expect(p.sequenceStepShape(0), StepShape.plate);
      expect(s.length, closeTo(1000, 1e-9)); // 保留轴向长度
      expect(s.width / s.height, closeTo(2, 1e-9));
      expect(s.volume, closeTo(p.volume, 1e-3));
      expect(p.sequenceStepFieldCount(0), 3);
      expect(p.sequenceStepFieldLabel(0, 0), '长');
      expect(p.sequenceStepFieldLabel(0, 1), '宽');
      expect(p.sequenceStepFieldLabel(0, 2), '高');
    });

    test('LIFO 被动尺寸随顺序切换', () {
      final p = ForgingProvider();
      p.setSideOrDiameter(600);
      p.setLength(1000);
      p.addSequenceStep();
      p.setSequenceStepShape(0, StepShape.plate);
      final s = plateStep(p, 0);
      final volume = p.volume;

      // 改长：高被动重算
      p.setSequenceStepField(0, 0, 800);
      expect(s.length, closeTo(800, 1e-9));
      expect(s.volume, closeTo(volume, 1e-3));

      // 再改宽：高仍是被动
      p.setSequenceStepField(0, 1, 500);
      expect(s.width, closeTo(500, 1e-9));
      expect(s.height, closeTo(volume / (800 * 500), 1e-9));

      // 最后改高：被动变为最早修改的"长"
      p.setSequenceStepField(0, 2, 300);
      expect(s.height, closeTo(300, 1e-9));
      expect(s.length, closeTo(volume / (500 * 300), 1e-9));
      expect(s.volume, closeTo(volume, 1e-3));
      expect(p.sequenceStepFieldIsActive(0, 2), isTrue);
      expect(p.sequenceStepFieldIsActive(0, 0), isFalse);
    });

    test('板坯卡片不显示变形与高径比', () {
      final p = ForgingProvider();
      p.setSideOrDiameter(600);
      p.setLength(1000);
      p.addSequenceStep();
      p.setSequenceStepShape(0, StepShape.plate);

      expect(p.sequenceStepDeformation(0), isNull);
      expect(p.sequenceStepAspectRatio(0), isNull);
    });
  });

  group('成品形状：环/管', () {
    test('按体积守恒生成，内径 = 0.6 外径', () {
      final p = ForgingProvider();
      p.setSideOrDiameter(600);
      p.setLength(1000);
      p.addSequenceStep();
      p.setSequenceStepShape(0, StepShape.ring);

      final s = ringStep(p, 0);
      expect(s.height, closeTo(1000, 1e-9));
      expect(s.inner / s.outer, closeTo(0.6, 1e-9));
      expect(s.volume, closeTo(p.volume, 1e-3));
      // 参数从左到右：内径、外径、高
      expect(p.sequenceStepFieldLabel(0, 0), '内径');
      expect(p.sequenceStepFieldLabel(0, 1), '外径');
      expect(p.sequenceStepFieldLabel(0, 2), '高');
    });

    test('从左到右依次输入内径/外径/高均生效', () {
      final p = ForgingProvider();
      p.setSideOrDiameter(600);
      p.setLength(1000);
      p.addSequenceStep();
      p.setSequenceStepShape(0, StepShape.ring);
      final s = ringStep(p, 0);
      final volume = p.volume;

      // 先输入最左侧的内径（远小于当前外径，不会被忽略）
      expect(p.setSequenceStepField(0, 0, 300), StepEditResult.ok);
      expect(s.inner, closeTo(300, 1e-9));
      expect(s.volume, closeTo(volume, 1e-3));

      expect(p.setSequenceStepField(0, 1, 900), StepEditResult.ok);
      expect(s.outer, closeTo(900, 1e-9));
      expect(s.volume, closeTo(volume, 1e-3));

      expect(p.setSequenceStepField(0, 2, 800), StepEditResult.ok);
      expect(s.height, closeTo(800, 1e-9));
      expect(s.volume, closeTo(volume, 1e-3));
      // 最后改高度 → 被动项变为最早输入的内径
      expect(
        s.inner,
        closeTo(math.sqrt(900 * 900 - 4 * volume / (math.pi * 800)), 1e-6),
      );
    });

    test('内径 ≥ 外径被忽略', () {
      final p = ForgingProvider();
      p.setSideOrDiameter(600);
      p.setLength(1000);
      p.addSequenceStep();
      p.setSequenceStepShape(0, StepShape.ring);
      final s = ringStep(p, 0);
      final before = s.inner;

      expect(p.setSequenceStepField(0, 0, s.outer * 1.2), StepEditResult.unbalanced);
      expect(s.inner, closeTo(before, 1e-12));
      expect(s.volume, closeTo(p.volume, 1e-3));
    });

    test('外径小于内径时忽略输入', () {
      final p = ForgingProvider();
      p.setSideOrDiameter(600);
      p.setLength(1000);
      p.addSequenceStep();
      p.setSequenceStepShape(0, StepShape.ring);
      final s = ringStep(p, 0);
      final beforeOuter = s.outer;
      final beforeHeight = s.height;

      expect(p.setSequenceStepField(0, 1, s.inner * 0.5), StepEditResult.unbalanced);
      expect(s.outer, closeTo(beforeOuter, 1e-12));
      expect(s.height, closeTo(beforeHeight, 1e-12));
    });

    test('内径允许为 0（退化为实心圆盘）', () {
      final p = ForgingProvider();
      p.setSideOrDiameter(600);
      p.setLength(1000);
      p.addSequenceStep();
      p.setSequenceStepShape(0, StepShape.ring);
      final s = ringStep(p, 0);

      expect(p.setSequenceStepField(0, 0, 0), StepEditResult.ok);
      expect(s.inner, 0);
      expect(s.volume, closeTo(p.volume, 1e-3));
    });

    test('修改高度得到新外径/内径组合仍守恒', () {
      final p = ForgingProvider();
      p.setSideOrDiameter(600);
      p.setLength(1000);
      p.addSequenceStep();
      p.setSequenceStepShape(0, StepShape.ring);
      final s = ringStep(p, 0);

      // 先改外径 → 被动为高度
      p.setSequenceStepField(0, 1, 1000);
      expect(s.outer, closeTo(1000, 1e-9));
      expect(s.volume, closeTo(p.volume, 1e-3));

      // 再改高度 → 被动变为内径
      p.setSequenceStepField(0, 2, 700);
      expect(s.height, closeTo(700, 1e-9));
      final expectedInner = math.sqrt(
        1000 * 1000 - 4 * p.volume / (math.pi * 700),
      );
      expect(s.inner, closeTo(expectedInner, 1e-6));
      expect(s.volume, closeTo(p.volume, 1e-3));
    });
  });

  group('成品形状：台阶', () {
    test('两段等径二等分，体积守恒', () {
      final p = ForgingProvider();
      p.setSideOrDiameter(600);
      p.setLength(1000);
      p.addSequenceStep();
      p.setSequenceStepShape(0, StepShape.stepped);

      final s = steppedStep(p, 0);
      expect(s.d1, closeTo(s.d2, 1e-9));
      expect(s.l1, closeTo(500, 1e-9));
      expect(s.l2, closeTo(500, 1e-9));
      expect(s.volume, closeTo(p.volume, 1e-3));
      expect(p.sequenceStepFieldCount(0), 4);
      expect(p.sequenceStepFieldLabel(0, 3), '长度2');
    });

    test('修改长度1后长度2被动重算', () {
      final p = ForgingProvider();
      p.setSideOrDiameter(600);
      p.setLength(1000);
      p.addSequenceStep();
      p.setSequenceStepShape(0, StepShape.stepped);
      final s = steppedStep(p, 0);

      p.setSequenceStepField(0, 1, 200);
      expect(s.l1, closeTo(200, 1e-9));
      final a1 = math.pi / 4 * s.d1 * s.d1;
      final a2 = math.pi / 4 * s.d2 * s.d2;
      expect(s.l2, closeTo((p.volume - a1 * 200) / a2, 1e-6));
      expect(s.volume, closeTo(p.volume, 1e-3));
    });

    test('单段体积超过总体积时忽略输入', () {
      final p = ForgingProvider();
      p.setSideOrDiameter(600);
      p.setLength(1000);
      p.addSequenceStep();
      p.setSequenceStepShape(0, StepShape.stepped);
      final s = steppedStep(p, 0);
      final before = s.l2;

      // 第一段长度远超可行值，剩余体积为负 → 无法配平
      expect(p.setSequenceStepField(0, 1, 5000), StepEditResult.unbalanced);
      expect(s.l2, closeTo(before, 1e-12));
    });
  });

  group('成品形状与后续卡片', () {
    test('成品形状之后可继续加方坯卡片：无变形、有高径比', () {
      final p = ForgingProvider();
      p.setSideOrDiameter(600);
      p.setLength(1000);
      p.addSequenceStep();
      p.setSequenceStepShape(0, StepShape.plate);
      p.addSequenceStep(); // 复制板坯
      expect(p.sequenceStepShape(1), StepShape.plate);

      p.setSequenceStepShape(1, StepShape.square);
      expect(p.sequenceStepShape(1), StepShape.square);
      expect(p.sequenceStepLabel(1), '-');
      expect(p.sequenceStepDeformation(1), isNull);
      expect(p.sequenceStepAspectRatio(1), isNotNull);
      expect(volumeAt(p, 1), closeTo(p.volume, 1e-3));
      // 沿用板坯的轴向长度
      expect(squareStep(p, 1).length, closeTo(plateStep(p, 0).length, 1e-9));
    });

    test('恢复连续方/圆后变形量重新可算', () {
      final p = ForgingProvider();
      p.setDeformationMode(DeformationMode.areaChange);
      p.setSideOrDiameter(600);
      p.setLength(1000);
      p.addSequenceStep(); // 卡0 方坯
      p.setSequenceStepShape(0, StepShape.plate);
      p.addSequenceStep();
      p.setSequenceStepShape(1, StepShape.square); // 卡1 方坯（上一步是板坯）
      p.addSequenceStep(); // 卡2 复制卡1

      expect(p.sequenceStepDeformation(1), isNull);
      expect(p.sequenceStepDeformation(2), closeTo(0, 1e-12));
      expect(p.sequenceStepLabel(2), '-');

      setSide(p, 2, 700);
      expect(p.sequenceStepLabel(2), '镦');
      expect(
        p.sequenceStepDeformation(2),
        closeTo((360000 - 490000) / 360000, 1e-9),
      );
    });

    test('连续方坯/圆坯段内仍按面积比例级联，遇到成品形状即停止', () {
      final p = ForgingProvider();
      p.setSideOrDiameter(600);
      p.setLength(1000);
      p.addSequenceStep();
      setSide(p, 0, 500); // 250000
      p.addSequenceStep();
      setSide(p, 1, 250); // 62500
      p.addSequenceStep();
      p.setSequenceStepShape(2, StepShape.plate); // 卡2 板坯
      final plateBefore = plateStep(p, 2).snapshot();
      p.addSequenceStep(); // 卡3 复制板坯

      setSide(p, 0, 700); // 卡0 → 490000
      expect(areaAt(p, 1), closeTo(490000 * (62500 / 250000), 1e-6));
      // 板坯参数不随方坯级联改变
      expect(plateStep(p, 2).width, closeTo(plateBefore.values[1], 1e-9));
      expect(plateStep(p, 2).length, closeTo(plateBefore.values[0], 1e-9));
    });

    test('形状切换保留轴向长度且体积守恒', () {
      final p = ForgingProvider();
      p.setSideOrDiameter(600);
      p.setLength(1000);
      p.addSequenceStep();
      final volume = p.volume;

      for (final shape in [
        StepShape.plate,
        StepShape.ring,
        StepShape.stepped,
        StepShape.round,
      ]) {
        p.setSequenceStepShape(0, shape);
        expect(p.sequenceStepShape(0), shape);
        expect(p.sequenceStepAxialLength(0), closeTo(1000, 1e-9));
        expect(volumeAt(p, 0), closeTo(volume, 1e-3));
      }
    });

    test('毛坯体积变化后成品形状保持主动尺寸并重算被动尺寸', () {
      final p = ForgingProvider();
      p.setSideOrDiameter(600);
      p.setLength(1000);
      p.addSequenceStep();
      p.setSequenceStepShape(0, StepShape.plate);
      final s = plateStep(p, 0);
      final lengthBefore = s.length;
      final widthBefore = s.width;

      p.setSideOrDiameter(700); // 体积变大
      expect(s.length, closeTo(lengthBefore, 1e-9));
      expect(s.width, closeTo(widthBefore, 1e-9));
      expect(s.volume, closeTo(p.volume, 1e-3));
    });

    test('撤销/重做恢复形状切换', () {
      final p = ForgingProvider();
      p.setSideOrDiameter(600);
      p.setLength(1000);
      p.addSequenceStep();
      p.setSequenceStepShape(0, StepShape.ring);
      expect(p.sequenceStepShape(0), StepShape.ring);

      p.undo();
      expect(p.sequenceStepShape(0), StepShape.square);
      p.redo();
      expect(p.sequenceStepShape(0), StepShape.ring);
    });
  });

  group('卡片派生信息', () {
    ForgingProvider baseProvider() {
      final p = ForgingProvider();
      p.setSideOrDiameter(600);
      p.setLength(1000);
      p.addSequenceStep();
      return p;
    }

    test('板坯：净重 + 断面', () {
      final p = baseProvider();
      p.setSequenceStepShape(0, StepShape.plate);
      final stats = p.sequenceStepStats(0);
      expect(stats.map((s) => s.label).toList(), ['净重', '断面']);
      expect(stats[0].value, '1624 kg');
      expect(stats[1].value, '849×424');
    });

    test('环/管：净重 + 壁厚', () {
      final p = baseProvider();
      p.setSequenceStepShape(0, StepShape.ring);
      final stats = p.sequenceStepStats(0);
      expect(stats.map((s) => s.label).toList(), ['净重', '壁厚']);
      expect(stats[1].value, '169 mm');
    });

    test('台阶：净重 + 总长', () {
      final p = baseProvider();
      p.setSequenceStepShape(0, StepShape.stepped);
      final stats = p.sequenceStepStats(0);
      expect(stats.map((s) => s.label).toList(), ['净重', '总长']);
      expect(stats[1].value, '1000 mm');
    });

    test('方坯/圆坯仅作为最后一张时显示净重', () {
      final p = baseProvider();
      p.addSequenceStep();

      expect(p.sequenceStepStats(0), isEmpty);
      expect(p.sequenceStepStats(1).map((s) => s.label).toList(), ['净重']);
      expect(p.sequenceStepStats(1).single.value, '1624 kg');
      expect(p.formatDisplayWeight(1623.6), '1624 kg');
    });

    test('重量显示单位：自动 / 固定 kg / 固定 g', () {
      final p = ForgingProvider();
      // 自动：小于 1 kg 用 g
      expect(p.formatDisplayWeight(0.35), '350 g');
      expect(p.formatDisplayWeight(1623.6), '1624 kg');

      p.setWeightDisplayMode(WeightDisplayMode.g);
      expect(p.formatDisplayWeight(1623.6), '1 623 600 g');

      p.setWeightDisplayMode(WeightDisplayMode.kg);
      expect(p.formatDisplayWeight(1623.6), '1624 kg');
    });

    test('重量显示单位持久化', () async {
      final p = ForgingProvider();
      p.setWeightDisplayMode(WeightDisplayMode.g);
      await p.loadSettings();
      expect(p.weightDisplayMode, WeightDisplayMode.g);
    });
  });

  group('单卡损耗', () {
    ForgingProvider baseProvider() {
      final p = ForgingProvider();
      p.setSideOrDiameter(600);
      p.setLength(1000);
      p.addSequenceStep();
      return p;
    }

    test('损耗从本卡开始累计扣除：截面积不变、长度变短', () {
      final p = baseProvider();
      final volume = p.volume;

      expect(p.sequenceStepLossPercent(0), 0);
      expect(p.setSequenceStepLoss(0, 2), StepEditResult.ok);

      expect(p.sequenceStepLossPercent(0), 2);
      expect(volumeAt(p, 0), closeTo(volume * 0.98, 1e-3));
      expect(areaAt(p, 0), closeTo(360000, 1e-6));
      expect(squareStep(p, 0).length, closeTo(980, 1e-6));
      expect(p.cumulativeLoss, closeTo(0.02, 1e-9));
    });

    test('下游卡片按损耗链累进重算', () {
      final p = baseProvider();
      p.addSequenceStep();
      final volume = p.volume;

      p.setSequenceStepLoss(0, 10);
      expect(volumeAt(p, 0), closeTo(volume * 0.9, 1e-3));
      expect(volumeAt(p, 1), closeTo(volume * 0.9, 1e-3));
      expect(squareStep(p, 1).length, closeTo(900, 1e-6));

      p.setSequenceStepLoss(1, 10);
      expect(volumeAt(p, 1), closeTo(volume * 0.81, 1e-3));
      expect(squareStep(p, 1).length, closeTo(810, 1e-6));
      expect(p.cumulativeLoss, closeTo(0.19, 1e-9));
    });

    test('新增卡片默认无损耗，体积等于上一张', () {
      final p = baseProvider();
      p.setSequenceStepLoss(0, 10);
      p.addSequenceStep();

      expect(p.sequenceStepLossPercent(1), 0);
      expect(volumeAt(p, 1), closeTo(volumeAt(p, 0), 1e-3));
      expect(areaAt(p, 1), closeTo(areaAt(p, 0), 1e-6));
    });

    test('删除卡片后下游按新的损耗链重算', () {
      final p = baseProvider();
      p.addSequenceStep();
      p.addSequenceStep();
      p.setSequenceStepLoss(0, 10);
      p.setSequenceStepLoss(1, 10);
      final volume = p.volume;

      p.removeSequenceStep(0);
      expect(p.sequenceStepCount, 2);
      expect(volumeAt(p, 0), closeTo(volume * 0.9, 1e-3));
      expect(volumeAt(p, 1), closeTo(volume * 0.9, 1e-3));
      expect(p.cumulativeLoss, closeTo(0.1, 1e-9));
    });

    test('毛坯变化后仍按损耗链计算', () {
      final p = baseProvider();
      p.setSequenceStepLoss(0, 10);
      p.setSideOrDiameter(700);

      expect(p.volume, closeTo(700 * 700 * 1000, 1e-3));
      expect(volumeAt(p, 0), closeTo(p.volume * 0.9, 1e-3));
      expect(areaAt(p, 0), closeTo(700 * 700, 1e-6));
      expect(squareStep(p, 0).length, closeTo(900, 1e-6));
    });

    test('损耗持久化', () async {
      final p = baseProvider();
      p.setSequenceStepLoss(0, 5);

      await p.loadSettings();
      expect(p.sequenceStepLossPercent(0), 5);
      expect(volumeAt(p, 0), closeTo(p.volume * 0.95, 1e-3));
    });

    test('损耗可撤销', () {
      final p = baseProvider();
      p.setSequenceStepLoss(0, 5);
      expect(p.sequenceStepLossPercent(0), 5);

      p.undo();
      expect(p.sequenceStepLossPercent(0), 0);
      p.redo();
      expect(p.sequenceStepLossPercent(0), 5);
    });

    test('损耗随计算方案保存与载入', () async {
      final p = baseProvider();
      p.setSequenceStepLoss(0, 5);
      p.saveCurrentAsNewScheme();

      await p.loadSettings();
      expect(p.schemes.single.steps.single.lossRate, closeTo(0.05, 1e-12));

      p.loadScheme('方案 1');
      expect(p.sequenceStepLossPercent(0), 5);
      expect(volumeAt(p, 0), closeTo(p.volume * 0.95, 1e-3));
    });

    test('损耗支持 0.1% 小数', () {
      final p = baseProvider();
      final volume = p.volume;

      expect(p.setSequenceStepLoss(0, 2.5), StepEditResult.ok);
      expect(p.sequenceStepLossPercent(0), 2.5);
      expect(volumeAt(p, 0), closeTo(volume * 0.975, 1e-3));
      expect(p.cumulativeLoss, closeTo(0.025, 1e-9));
    });

    test('切换形状保留损耗并按新体积配平', () {
      final p = baseProvider();
      p.setSequenceStepLoss(0, 10);
      p.setSequenceStepShape(0, StepShape.plate);

      expect(p.sequenceStepShape(0), StepShape.plate);
      expect(p.sequenceStepLossPercent(0), 10);
      expect(volumeAt(p, 0), closeTo(p.volume * 0.9, 1e-3));
    });

    test('非法损耗百分比被忽略', () {
      final p = baseProvider();
      expect(p.setSequenceStepLoss(0, -1), StepEditResult.invalidValue);
      expect(p.setSequenceStepLoss(0, 51), StepEditResult.invalidValue);
      expect(p.sequenceStepLossPercent(0), 0);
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

    test('自定义主题色可添加、删除并持久化', () async {
      SharedPreferences.setMockInitialValues({});
      final p = ForgingProvider();
      expect(p.themeColorOptions.length, kThemeColorOptions.length);
      expect(p.nextThemeColorName, '自定义1');

      expect(
        p.addThemeColor(name: '我的蓝', color: const Color(0xFF123456)),
        isTrue,
      );
      expect(p.themeColorName, '我的蓝');
      expect(p.themeColorOptions.last.name, '我的蓝');
      expect(p.themeColorOption.seed.toARGB32(), 0xFF123456);

      // 重名 / 重色被拒绝
      expect(
        p.addThemeColor(name: '我的蓝', color: const Color(0xFF00FF00)),
        isFalse,
      );
      expect(
        p.addThemeColor(name: '另一个', color: const Color(0xFF123456)),
        isFalse,
      );

      await p.loadSettings();
      expect(p.themeColorName, '我的蓝');
      expect(p.themeColorOptions.length, kThemeColorOptions.length + 1);
      expect(p.themeColorOptions.last.seed.toARGB32(), 0xFF123456);

      // 删除当前色 → 回退到第一个剩余色
      expect(p.removeThemeColor('我的蓝'), isTrue);
      expect(p.themeColorName, kThemeColorOptions.first.name);
      expect(p.themeColorOptions.length, kThemeColorOptions.length);
    });

    test('至少保留一个主题色', () {
      final p = ForgingProvider();
      while (p.themeColorOptions.length > 1) {
        p.removeThemeColor(p.themeColorOptions.last.name);
      }
      expect(p.themeColorOptions.length, 1);
      expect(p.removeThemeColor(p.themeColorOptions.first.name), isFalse);
      expect(p.themeColorOptions.length, 1);
    });

    test('自定义主题色按名称随设置恢复', () async {
      SharedPreferences.setMockInitialValues({
        'themeColorOptions': jsonEncode([
          for (final o in kThemeColorOptions) o.toJson(),
          const ThemeColorOption('我的蓝', Color(0xFF123456)).toJson(),
        ]),
        'themeColor': '我的蓝',
      });
      final p = ForgingProvider();
      await p.loadSettings();

      expect(p.themeColorName, '我的蓝');
      expect(p.themeColorOption.seed.toARGB32(), 0xFF123456);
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

  group('动效与反馈设置', () {
    test('默认开启，可切换并持久化', () async {
      final p = ForgingProvider();
      expect(p.animationsEnabled, isTrue);
      expect(p.hapticsEnabled, isTrue);

      p.setAnimationsEnabled(false);
      p.setHapticsEnabled(false);
      expect(p.animationsEnabled, isFalse);
      expect(p.hapticsEnabled, isFalse);

      await p.loadSettings();
      expect(p.animationsEnabled, isFalse);
      expect(p.hapticsEnabled, isFalse);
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
      expect(p.displayPrecision, 5);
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
      expect(p.sequenceStepShape(0), StepShape.square);
      expect(p.sequenceStepShape(1), StepShape.round);
      expect(areaAt(p, 0), closeTo(250000, 1e-6));
      expect(areaAt(p, 1), closeTo(400000, 1e-6));
      for (var i = 0; i < 4; i++) {
        expect(volumeAt(p, i), closeTo(p.volume, 1e-6));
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

    test('成品形状卡片持久化后恢复', () async {
      final p = ForgingProvider();
      p.setSideOrDiameter(600);
      p.setLength(1000);
      p.addSequenceStep();
      p.setSequenceStepShape(0, StepShape.plate);
      p.addSequenceStep();
      p.setSequenceStepShape(1, StepShape.ring);
      p.addSequenceStep();
      p.setSequenceStepShape(2, StepShape.stepped);

      await p.loadSettings(); // 重新加载

      expect(p.sequenceStepCount, 3);
      expect(p.sequenceStepShape(0), StepShape.plate);
      expect(p.sequenceStepShape(1), StepShape.ring);
      expect(p.sequenceStepShape(2), StepShape.stepped);
      for (var i = 0; i < 3; i++) {
        expect(volumeAt(p, i), closeTo(p.volume, 1e-3));
      }
    });

    test('旧格式序列卡片按方坯/圆坯恢复', () async {
      SharedPreferences.setMockInitialValues({
        'baseSide': 500.0,
        'baseLength': 900.0,
        'baseShape': 'square',
        'seqStepShapes': ['square', 'round'],
        'seqStepAreas': ['250000', '400000'],
      });
      final p = ForgingProvider();
      await p.loadSettings();
      expect(p.sequenceStepCount, 2);
      expect(p.sequenceStepShape(0), StepShape.square);
      expect(p.sequenceStepShape(1), StepShape.round);
      expect(areaAt(p, 0), closeTo(250000, 1e-6));
      expect(areaAt(p, 1), closeTo(400000, 1e-6));
    });

    test('旧版本环/管尺寸顺序（外径在前）自动迁移', () async {      SharedPreferences.setMockInitialValues({
        'baseSide': 600.0,
        'baseLength': 1000.0,
        'baseWeight': 1623.6,
        'baseShape': 'square',
        'seqSteps': jsonEncode([
          {
            's': 'ring',
            'v': [846.28, 507.77, 1000.0],
            'o': [0, 1, 2],
          },
        ]),
      });
      final p = ForgingProvider();
      await p.loadSettings();

      final s = ringStep(p, 0);
      expect(s.inner, closeTo(507.77, 1e-6));
      expect(s.outer, closeTo(846.28, 1e-6));
      expect(p.sequenceStepFieldLabel(0, 0), '内径');
      expect(s.volume, closeTo(p.volume, 1e-3));
    });

    test('显示精度支持 0.1 并兼容旧版整数设置', () async {
      SharedPreferences.setMockInitialValues({'displayPrecision': 0.1});
      final p = ForgingProvider();
      await p.loadSettings();
      expect(p.displayPrecision, 0.1);
      expect(p.displayDecimals, 1);

      SharedPreferences.setMockInitialValues({'displayRounding': 5});
      final p2 = ForgingProvider();
      await p2.loadSettings();
      expect(p2.displayPrecision, 5);
      expect(p2.displayDecimals, 0);
    });
  });

  group('默认设置', () {
    test('新安装默认：锻造惯例 + 边长', () {
      final p = ForgingProvider();
      expect(p.deformationMode, DeformationMode.forgingConvention);
      expect(p.aspectRatioMode, AspectRatioMode.sideLength);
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
      p.setAspectRatioMode(AspectRatioMode.equivalentDiameter);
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
      final before = p.sequenceStepAspectRatio(0)!;
      setSide(p, 0, 700);
      expect(p.sequenceStepAspectRatio(0), isNot(closeTo(before, 1e-6)));
      expect(p.sequenceStepAspectRatio(0)!.isFinite, isTrue);
    });
  });

  group('撤销/重做', () {
    test('撤销/重做序列编辑', () {
      final p = ForgingProvider();
      p.setSideOrDiameter(600);
      p.setLength(1000);
      p.addSequenceStep();
      expect(p.sequenceStepCount, 1);
      expect(sideAt(p, 0), 600);

      setSide(p, 0, 700);
      expect(sideAt(p, 0), 700);

      p.undo();
      expect(sideAt(p, 0), 600);

      p.undo(); // 撤销新增卡片
      expect(p.sequenceStepCount, 0);

      p.redo();
      expect(p.sequenceStepCount, 1);
      expect(sideAt(p, 0), 600);

      p.redo();
      expect(sideAt(p, 0), 700);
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

    test('被拒绝的尺寸修改不产生撤销步骤', () {
      final p = ForgingProvider();
      p.setSideOrDiameter(600);
      p.setLength(1000);
      p.addSequenceStep();
      p.setSequenceStepShape(0, StepShape.ring);
      final s = ringStep(p, 0);

      expect(p.setSequenceStepField(0, 0, s.outer * 1.5), StepEditResult.unbalanced);
      // 撤销应回到形状切换前的方坯卡片，说明失败修改没有入栈
      p.undo();
      expect(p.sequenceStepShape(0), StepShape.square);
    });
  });

  group('变形量计算方式设置', () {
    test('截面变化率：镦粗显示面积变化率 44%', () {
      final p = ForgingProvider();
      p.setDeformationMode(DeformationMode.areaChange);
      p.setSideOrDiameter(150);
      p.setLength(300);
      p.addSequenceStep();
      setSide(p, 0, 180);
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
      setSide(p, 0, 180);
      p.setDeformationMode(DeformationMode.forgingConvention);
      // 高度压缩率 = (300 − 208.33) / 300 ≈ 30.56%
      final l = squareStep(p, 0).length;
      expect(
        p.sequenceStepDeformation(0)!.abs(),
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
      setSide(p, 0, 500);
      p.setDeformationMode(DeformationMode.forgingConvention);
      expect(
        p.sequenceStepDeformation(0),
        closeTo((360000 - 250000) / 360000, 1e-9),
      );
    });
  });

  group('高径比分母设置', () {
    test('等效直径作为分母', () {
      final p = ForgingProvider();
      p.setAspectRatioMode(AspectRatioMode.equivalentDiameter);
      p.setSideOrDiameter(150);
      p.setLength(300);
      p.addSequenceStep();
      setSide(p, 0, 180);
      final eqD = 2 * math.sqrt(32400 / math.pi);
      expect(
        p.sequenceStepAspectRatio(0),
        closeTo(squareStep(p, 0).length / eqD, 1e-9),
      );
    });

    test('方坯选边长时用长度÷边长', () {
      final p = ForgingProvider();
      p.setSideOrDiameter(150);
      p.setLength(300);
      p.addSequenceStep();
      setSide(p, 0, 180);
      p.setAspectRatioMode(AspectRatioMode.sideLength);
      expect(
        p.sequenceStepAspectRatio(0),
        closeTo(squareStep(p, 0).length / 180, 1e-9),
      );
    });

    test('圆柱不受分母设置影响', () {
      final p = ForgingProvider();
      p.setSideOrDiameter(150);
      p.setLength(300);
      p.addSequenceStep();
      p.setSequenceStepShape(0, StepShape.round);
      final byDiameter = p.sequenceStepAspectRatio(0);
      p.setAspectRatioMode(AspectRatioMode.sideLength);
      expect(p.sequenceStepAspectRatio(0), closeTo(byDiameter!, 1e-9));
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
      setSide(p, 0, 700);
      p.saveCurrentAsNewScheme(); // 方案 1：边长 600、卡 700
      p.saveCurrentAsNewScheme(); // 方案 2：相同内容，当前=方案 2
      setSide(p, 0, 300); // 方案 2 实时写回为 300

      p.loadScheme('方案 1');
      expect(p.sideOrDiameter, 600);
      expect(sideAt(p, 0), 700);
      expect(p.currentSchemeName, '方案 1');

      p.undo(); // 撤销载入
      expect(sideAt(p, 0), 300);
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
      expect(p.currentSchemeName, '方案 1'); // 冷启动恢复当前方案名
    });

    test('当前方案名冷启动恢复，方案被删后回退未命名', () async {
      final p = ForgingProvider();
      p.setSideOrDiameter(600);
      p.setLength(1000);
      p.saveCurrentAsNewScheme();
      await p.loadSettings();
      expect(p.currentSchemeLabel, '方案 1');
      p.deleteScheme('方案 1');
      await p.loadSettings();
      expect(p.currentSchemeName, isNull);
      expect(p.currentSchemeLabel, '未命名方案');
    });

    test('成品形状方案保存/载入', () async {
      final p = ForgingProvider();
      p.setSideOrDiameter(600);
      p.setLength(1000);
      p.addSequenceStep();
      p.setSequenceStepShape(0, StepShape.ring);
      p.addSequenceStep();
      p.setSequenceStepShape(1, StepShape.stepped);
      p.saveCurrentAsNewScheme();

      await p.loadSettings();
      expect(p.schemes.single.steps.length, 2);
      expect(p.schemes.single.steps[0].shape, StepShape.ring);
      expect(p.schemes.single.steps[1].shape, StepShape.stepped);

      p.loadScheme('方案 1');
      expect(p.sequenceStepShape(0), StepShape.ring);
      expect(p.sequenceStepShape(1), StepShape.stepped);
      expect(volumeAt(p, 0), closeTo(p.volume, 1e-3));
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

    test('旧格式方案（[是否方形, 截面积]）可读取', () async {
      SharedPreferences.setMockInitialValues({
        'baseSide': 600.0,
        'baseLength': 1000.0,
        'baseWeight': 1623.6,
        'baseShape': 'square',
        'schemes': jsonEncode([
          {
            'name': '方案 1',
            'weight': 1623.6,
            'side': 600.0,
            'length': 1000.0,
            'shape': 'square',
            'modOrder': ['side', 'length', 'weight'],
            'steps': [
              [true, 250000],
              [false, 400000],
            ],
            'grade': 'TA1',
            'density': 4.51,
          },
        ]),
      });
      final p = ForgingProvider();
      await p.loadSettings();
      expect(p.schemes.single.steps.length, 2);
      expect(p.schemes.single.steps[0].shape, StepShape.square);
      expect(p.schemes.single.steps[1].shape, StepShape.round);

      p.loadScheme('方案 1');
      expect(p.sequenceStepShape(0), StepShape.square);
      expect(p.sequenceStepShape(1), StepShape.round);
      expect(areaAt(p, 0), closeTo(250000, 1e-6));
      expect(areaAt(p, 1), closeTo(400000, 1e-6));
    });
  });
}
