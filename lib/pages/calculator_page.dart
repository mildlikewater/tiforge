import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../models/forging_provider.dart';
import '../theme/app_constants.dart';
import '../widgets/matrix_panel.dart';
import '../widgets/scheme_drawer.dart';
import '../widgets/sequence_panel.dart';

class CalculatorPage extends StatelessWidget {
  const CalculatorPage({super.key});

  @override
  Widget build(BuildContext context) {
    final p = context.watch<ForgingProvider>();

    // 点击页面空白处时取消输入焦点，避免焦点一直停留在输入卡片上。
    return GestureDetector(
      behavior: HitTestBehavior.translucent,
      onTap: () => FocusManager.instance.primaryFocus?.unfocus(),
      child: Scaffold(
        appBar: AppBar(
          // 左上角书签按钮：打开计算方案抽屉（替代原"TiForge"标题）
          leading: Builder(
            builder: (context) => IconButton(
              icon: const Icon(Icons.bookmark_outline),
              tooltip: '计算方案',
              onPressed: () => Scaffold.of(context).openDrawer(),
            ),
          ),
          actions: [
            PopupMenuButton<String>(
              tooltip: '选择牌号',
              onSelected: (name) {
                final grade = p.alloyGrades
                    .where((g) => g.name == name)
                    .firstOrNull;
                if (grade != null) p.setAlloyGrade(grade);
              },
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 12),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      p.alloyGradeName,
                      style: TextStyle(
                        fontSize:
                            Theme.of(context).textTheme.titleLarge?.fontSize ??
                            22,
                        fontWeight: FontWeight.w600,
                        color: Theme.of(context).colorScheme.onSurface,
                      ),
                    ),
                    const Icon(Icons.arrow_drop_down),
                  ],
                ),
              ),
              itemBuilder: (context) {
                final cs = Theme.of(context).colorScheme;
                return [
                  for (final g in p.alloyGrades)
                    PopupMenuItem(
                      value: g.name,
                      child: Row(
                        children: [
                          Icon(
                            g.name == p.alloyGradeName
                                ? Icons.check_circle
                                : Icons.radio_button_unchecked,
                            size: 16,
                            color: g.name == p.alloyGradeName
                                ? cs.primary
                                : cs.outlineVariant,
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              g.name,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(fontSize: 14),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Text(
                            g.density.toStringAsFixed(2),
                            style: TextStyle(
                              fontSize: 12,
                              color: cs.onSurfaceVariant,
                            ),
                          ),
                        ],
                      ),
                    ),
                ];
              },
            ),
          ],
        ),
        drawer: const SchemeDrawer(),
        body: SingleChildScrollView(
          padding: EdgeInsets.fromLTRB(
            kSpace16,
            0,
            kSpace16,
            MediaQuery.viewPaddingOf(context).bottom + kFloatingNavClearance,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // 2x2 Matrix Panel
              const MatrixPanel(),
              const SizedBox(height: kSpace20),

              // 自由镦拔序列卡片
              const SequencePanel(),
            ],
          ),
        ),
      ),
    );
  }
}
