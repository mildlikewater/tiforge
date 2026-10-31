import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';
import 'package:tiforge/models/billet_solver.dart';
import 'package:tiforge/models/forge_types.dart';
import 'package:tiforge/models/sequence.dart';

void main() {
  StepSnapshot plate() => StepSnapshot(
    shape: StepShape.plate,
    values: const [1000, 500, 400],
    modOrder: const [0, 1, 2],
  );

  test('无损耗时按成品体积反推毛坯', () {
    final solution = BilletSolver.solve(
      target: plate(),
      density: 4.51,
      lossPercent: 0,
      billetIsSquare: true,
      fixedLength: true,
      fixedValue: 1000,
    );

    expect(solution, isNotNull);
    final volume = 1000 * 500 * 400.0;
    expect(solution!.targetVolume, closeTo(volume, 1e-6));
    expect(solution.billetVolume, closeTo(volume, 1e-6));
    expect(solution.weightKg, closeTo(volume * 4.51e-6, 1e-6));
    expect(solution.sideOrDiameter, closeTo(math.sqrt(volume / 1000), 1e-6));
    expect(solution.length, closeTo(1000, 1e-9));
  });

  test('损耗会放大所需毛坯体积与重量', () {
    final solution = BilletSolver.solve(
      target: plate(),
      density: 4.51,
      lossPercent: 10,
      billetIsSquare: true,
      fixedLength: true,
      fixedValue: 1000,
    );

    final volume = 1000 * 500 * 400.0;
    expect(solution, isNotNull);
    expect(solution!.billetVolume, closeTo(volume / 0.9, 1e-3));
    expect(solution.weightKg, closeTo(volume / 0.9 * 4.51e-6, 1e-6));
    expect(
      solution.sideOrDiameter,
      closeTo(math.sqrt(volume / 0.9 / 1000), 1e-6),
    );
  });

  test('以边长/直径为固定项时反推长度', () {
    final solution = BilletSolver.solve(
      target: plate(),
      density: 4.51,
      lossPercent: 0,
      billetIsSquare: true,
      fixedLength: false,
      fixedValue: 500,
    );

    final volume = 1000 * 500 * 400.0;
    expect(solution, isNotNull);
    expect(solution!.sideOrDiameter, closeTo(500, 1e-9));
    expect(solution.length, closeTo(volume / (500 * 500), 1e-6));
  });

  test('圆坯按等效直径反推', () {
    final solution = BilletSolver.solve(
      target: plate(),
      density: 4.51,
      lossPercent: 0,
      billetIsSquare: false,
      fixedLength: true,
      fixedValue: 1000,
    );

    final volume = 1000 * 500 * 400.0;
    final area = volume / 1000;
    expect(solution, isNotNull);
    expect(
      solution!.sideOrDiameter,
      closeTo(2 * math.sqrt(area / math.pi), 1e-6),
    );
  });

  test('板坯按固定的两格反推第三格', () {
    final volume = 1000 * 500 * 400.0;
    final solution = BilletSolver.solvePlate(
      target: plate(),
      density: 4.51,
      lossPercent: 0,
      dims: const [1000, 600, 0],
      derivedIndex: 2,
    );

    expect(solution, isNotNull);
    expect(solution!.length, closeTo(1000, 1e-9));
    expect(solution.width, closeTo(600, 1e-9));
    expect(solution.height, closeTo(volume / (1000 * 600), 1e-6));
    expect(solution.weightKg, closeTo(volume * 4.51e-6, 1e-6));
  });
  test('非法输入返回 null', () {
    expect(
      BilletSolver.solve(
        target: StepSnapshot(
          shape: StepShape.plate,
          values: const [0, 500, 400],
          modOrder: const [0, 1, 2],
        ),
        density: 4.51,
        lossPercent: 0,
        billetIsSquare: true,
        fixedLength: true,
        fixedValue: 1000,
      ),
      isNull,
    );
    expect(
      BilletSolver.solve(
        target: plate(),
        density: 4.51,
        lossPercent: 100,
        billetIsSquare: true,
        fixedLength: true,
        fixedValue: 1000,
      ),
      isNull,
    );
    expect(
      BilletSolver.solve(
        target: plate(),
        density: 0,
        lossPercent: 0,
        billetIsSquare: true,
        fixedLength: true,
        fixedValue: 1000,
      ),
      isNull,
    );
  });
}
