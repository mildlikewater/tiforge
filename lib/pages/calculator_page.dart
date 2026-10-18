import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/forging_provider.dart';
import '../theme/app_constants.dart';
import '../theme/app_experience.dart';
import '../theme/design_tokens.dart';
import '../widgets/matrix_panel.dart';
import '../widgets/sequence_panel.dart';

class CalculatorPage extends StatelessWidget {
  const CalculatorPage({super.key, required this.onOpenSchemes});

  /// 点击左上角“计算方案”时由外层 AppShell 打开方案侧边栏。
  final VoidCallback onOpenSchemes;

  @override
  Widget build(BuildContext context) {
    final p = context.watch<ForgingProvider>();

    // 点击页面空白处时取消输入焦点，避免焦点一直停留在输入卡片上。
    return GestureDetector(
      behavior: HitTestBehavior.translucent,
      onTap: () => FocusManager.instance.primaryFocus?.unfocus(),
      child: Scaffold(
        appBar: AppBar(
          title: Tooltip(
            message: '计算方案',
            child: InkWell(
              borderRadius: BorderRadius.circular(kRadiusChip),
              onTap: onOpenSchemes,
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 2,
                  vertical: kSpace4,
                ),
                child: Row(
                  children: [
                    const Icon(Icons.layers_outlined, size: 18),
                    const SizedBox(width: 6),
                    Flexible(
                      child: Text(
                        p.currentSchemeLabel,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppTextStyles.pageTitle.copyWith(
                          fontSize: 18,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          actions: [
            _GradeMenu(provider: p),
            const SizedBox(width: kSpace8),
          ],
        ),
        body: SingleChildScrollView(
          padding: EdgeInsets.fromLTRB(
            kPagePadding,
            kSpace4,
            kPagePadding,
            MediaQuery.viewPaddingOf(context).bottom + kFloatingNavClearance,
          ),
          child: const Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              MatrixPanel(),
              SizedBox(height: kCardGap),
              SequencePanel(),
            ],
          ),
        ),
      ),
    );
  }
}

/// 右上角牌号选择：当前牌号 + 下拉菜单（菜单项显示密度）。
class _GradeMenu extends StatelessWidget {
  const _GradeMenu({required this.provider});

  final ForgingProvider provider;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final experience = AppExperience.of(context);

    return PopupMenuButton<String>(
      popUpAnimationStyle: AnimationStyle(
        duration: experience.motion(
          context,
          const Duration(milliseconds: 110),
        ),
        reverseDuration: experience.motion(
          context,
          const Duration(milliseconds: 80),
        ),
        curve: Curves.easeOutCubic,
        reverseCurve: Curves.easeInCubic,
      ),
      tooltip: '选择牌号',
      offset: const Offset(0, 8),
      onSelected: (name) {
        final grade = provider.alloyGrades
            .where((g) => g.name == name)
            .firstOrNull;
        if (grade != null) provider.setAlloyGrade(grade);
      },
      itemBuilder: (context) => [
        for (final g in provider.alloyGrades)
          PopupMenuItem<String>(
            value: g.name,
            height: 44,
            child: Row(
              children: [
                SizedBox(
                  width: 20,
                  child: g.name == provider.alloyGradeName
                      ? Icon(Icons.check, size: 16, color: cs.primary)
                      : null,
                ),
                Text(
                  g.name,
                  style: AppTextStyles.body.copyWith(
                    fontWeight: g.name == provider.alloyGradeName
                        ? FontWeight.w600
                        : FontWeight.w400,
                    color: g.name == provider.alloyGradeName
                        ? cs.primary
                        : AppPalette.ink,
                  ),
                ),
                const Spacer(),
                Text(
                  g.density.toStringAsFixed(2),
                  style: AppTextStyles.numeric(
                    size: 11,
                    weight: FontWeight.w400,
                    color: AppPalette.inkTertiary,
                  ),
                ),
              ],
            ),
          ),
      ],
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              provider.alloyGradeName,
              style: AppTextStyles.pageTitle.copyWith(
                fontSize: 18,
                color: AppPalette.ink,
              ),
            ),
            const SizedBox(width: 2),
            const Icon(
              Icons.keyboard_arrow_down,
              size: 18,
              color: AppPalette.inkTertiary,
            ),
          ],
        ),
      ),
    );
  }
}
