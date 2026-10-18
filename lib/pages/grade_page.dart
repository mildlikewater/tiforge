import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/forging_provider.dart';
import '../theme/app_constants.dart';
import '../theme/design_tokens.dart';
import '../widgets/app_text_field.dart';

/// 独立的牌号管理界面：查看、选择、添加、编辑、删除牌号。
class GradePage extends StatelessWidget {
  const GradePage({super.key});

  @override
  Widget build(BuildContext context) {
    final p = context.watch<ForgingProvider>();

    return Scaffold(
      appBar: AppBar(title: const Text('牌号管理')),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(
            kPagePadding,
            kSpace4,
            kPagePadding,
            kSpace24,
          ),
          children: [
            Text(
              '点击牌号可设为当前牌号，也可添加、编辑或删除。',
              style: AppTextStyles.caption.copyWith(
                color: AppPalette.inkTertiary,
              ),
            ),
            const SizedBox(height: 16),
            Container(
              decoration: appCardDecoration(),
              child: Column(
                children: [
                  for (var i = 0; i < p.alloyGrades.length; i++) ...[
                    if (i > 0) const Divider(height: 1),
                    _GradeRow(
                      name: p.alloyGrades[i].name,
                      density: p.alloyGrades[i].density,
                      selected: p.alloyGrades[i].name == p.alloyGradeName,
                      onSelect: () => p.setAlloyGrade(p.alloyGrades[i]),
                      onEdit: () => _showGradeDialog(
                        context,
                        p,
                        oldName: p.alloyGrades[i].name,
                      ),
                      onDelete: () =>
                          p.removeAlloyGrade(p.alloyGrades[i].name),
                    ),
                  ],
                  const Divider(height: 1),
                  InkWell(
                    onTap: () => _showGradeDialog(context, p),
                    child: const SizedBox(
                      height: 52,
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(Icons.add, size: 18, color: AppPalette.ink),
                          SizedBox(width: 6),
                          Text('添加牌号', style: AppTextStyles.body),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _showGradeDialog(
    BuildContext context,
    ForgingProvider p, {
    String? oldName,
  }) async {
    final existing = oldName == null
        ? null
        : p.alloyGrades.where((g) => g.name == oldName).firstOrNull;
    final nameCtrl = TextEditingController(text: existing?.name ?? '');
    final densityCtrl = TextEditingController(
      text: (existing?.density ?? 4.51).toString(),
    );

    final ok = await showDialog<bool>(
      context: context,
      barrierColor: AppPalette.ink.withValues(alpha: .28),
      builder: (dialogContext) => AlertDialog(
        title: Text(oldName == null ? '添加牌号' : '编辑牌号'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            AppTextField(
              label: '名称',
              controller: nameCtrl,
              autofocus: true,
            ),
            const SizedBox(height: 10),
            AppTextField(
              label: '密度 (g/cm³)',
              controller: densityCtrl,
              keyboardType: const TextInputType.numberWithOptions(
                decimal: true,
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('取消'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('确定'),
          ),
        ],
      ),
    );

    if (ok != true) return;
    final name = nameCtrl.text.trim();
    final density = double.tryParse(densityCtrl.text);
    if (name.isEmpty || density == null || density <= 0) return;

    if (oldName == null) {
      p.addAlloyGrade(name, density);
    } else {
      p.updateAlloyGrade(oldName, name, density);
    }
  }
}

class _GradeRow extends StatelessWidget {
  final String name;
  final double density;
  final bool selected;
  final VoidCallback onSelect;
  final VoidCallback onEdit;
  final VoidCallback onDelete;

  const _GradeRow({
    required this.name,
    required this.density,
    required this.selected,
    required this.onSelect,
    required this.onEdit,
    required this.onDelete,
  });

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;

    return InkWell(
      onTap: onSelect,
      child: SizedBox(
        height: 60,
        child: Padding(
          padding: const EdgeInsets.only(left: kCardPadding, right: 4),
          child: Row(
            children: [
              SizedBox(
                width: 20,
                child: selected
                    ? Icon(Icons.check, size: 18, color: cs.primary)
                    : const Icon(
                        Icons.circle_outlined,
                        size: 16,
                        color: AppPalette.inkTertiary,
                      ),
              ),
              const SizedBox(width: 8),
              Text(
                name,
                style: AppTextStyles.body.copyWith(
                  fontWeight: selected ? FontWeight.w600 : FontWeight.w400,
                  color: selected ? cs.primary : AppPalette.ink,
                ),
              ),
              const Spacer(),
              Text(
                '${density.toStringAsFixed(2)} g/cm³',
                style: AppTextStyles.numeric(
                  size: 11,
                  weight: FontWeight.w400,
                  color: AppPalette.inkTertiary,
                ),
              ),
              const SizedBox(width: 4),
              IconButton(
                tooltip: '编辑',
                visualDensity: VisualDensity.compact,
                constraints: const BoxConstraints.tightFor(
                  width: 36,
                  height: 36,
                ),
                padding: EdgeInsets.zero,
                icon: const Icon(
                  Icons.edit_outlined,
                  size: 18,
                  color: AppPalette.inkSecondary,
                ),
                onPressed: onEdit,
              ),
              IconButton(
                tooltip: '删除',
                visualDensity: VisualDensity.compact,
                constraints: const BoxConstraints.tightFor(
                  width: 36,
                  height: 36,
                ),
                padding: EdgeInsets.zero,
                icon: const Icon(
                  Icons.delete_outline,
                  size: 18,
                  color: AppPalette.inkSecondary,
                ),
                onPressed: onDelete,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
