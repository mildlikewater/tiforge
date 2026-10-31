import 'package:flutter_test/flutter_test.dart';
import 'package:tiforge/models/billet_solver.dart';
import 'package:tiforge/models/solver_controller.dart';

void main() {
  group('SolverController 板坯联动', () {
    test('默认板坯：长宽固定、高由体积反推', () {
      final c = SolverController()..setBilletShape(BilletShape.plate);

      // 成品 1000×600×300 → 1.8e8；长宽固定 1000×600 → 高 300
      expect(c.plateDims[0], closeTo(1000, 1e-6));
      expect(c.plateDims[1], closeTo(600, 1e-6));
      expect(c.plateDims[2], closeTo(300, 1e-6));
    });

    test('改长后仍由高反推；改高后改由宽反推', () {
      final c = SolverController()..setBilletShape(BilletShape.plate);

      c.setPlateDim(0, 1200); // 长主动
      expect(c.plateDims[0], closeTo(1200, 1e-6));
      expect(c.plateDims[2], closeTo(250, 1e-6));

      c.setPlateDim(2, 400); // 高主动 → 宽变为反推
      expect(c.plateDims[2], closeTo(400, 1e-6));
      expect(c.plateDims[1], closeTo(375, 1e-6));
    });

    test('损耗放大所需体积后反推格同步更新', () {
      final c = SolverController()..setBilletShape(BilletShape.plate);
      c.setPlateDim(0, 1200);
      c.setPlateDim(2, 400);

      c.setLoss(10); // 1.8e8 / 0.9 = 2e8；宽 = 2e8 / (1200×400)
      expect(c.plateDims[1], closeTo(200000000 / (1200 * 400), 1e-6));
    });

    test('板坯结果重量按体积与密度计算', () {
      final c = SolverController()..setBilletShape(BilletShape.plate);
      final solution = c.plateSolution(4.51);

      expect(solution, isNotNull);
      expect(solution!.weightKg, closeTo(180000000 * 4.51e-6, 1e-6));
      expect(solution.length, closeTo(1000, 1e-6));
      expect(solution.width, closeTo(600, 1e-6));
      expect(solution.height, closeTo(300, 1e-6));
    });
  });

  group('SolverController 方/圆毛坯', () {
    test('默认以长度 1000 反推边长', () {
      final c = SolverController();
      final solution = c.squareSolution(4.51);

      expect(solution, isNotNull);
      expect(solution!.length, closeTo(1000, 1e-6));
      expect(solution.sideOrDiameter, closeTo(424.26, 0.01));
    });

    test('改边长后改为反推长度', () {
      final c = SolverController()..setBilletSide(500);
      final solution = c.squareSolution(4.51);

      expect(solution, isNotNull);
      expect(solution!.sideOrDiameter, closeTo(500, 1e-6));
      expect(solution.length, closeTo(720, 1e-6));
    });
  });
}
