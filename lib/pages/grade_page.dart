import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../models/forging_provider.dart';

/// 独立的牌号管理界面：查看、选择、添加、编辑、删除牌号。
class GradePage extends StatelessWidget {
  const GradePage({super.key});

  @override
  Widget build(BuildContext context) {
    final p = context.watch<ForgingProvider>();
    final cs = Theme.of(context).colorScheme;

    return Scaffold(
      appBar: AppBar(
        toolbarHeight: 0,
        backgroundColor: cs.surface,
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
          children: [
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Text(
                '牌号管理',
                style: TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w700,
                  color: cs.primary,
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Text(
                '点击牌号可设为当前牌号，也可添加、编辑或删除。',
                style: TextStyle(fontSize: 12, color: cs.onSurfaceVariant),
              ),
            ),
            for (final g in p.alloyGrades)
              ListTile(
                contentPadding: EdgeInsets.zero,
                dense: true,
                leading: Icon(
                  g.name == p.alloyGradeName
                      ? Icons.check_circle
                      : Icons.radio_button_unchecked,
                  size: 18,
                  color: g.name == p.alloyGradeName
                      ? cs.primary
                      : cs.outlineVariant,
                ),
                title: Text(g.name),
                subtitle: Text('${g.density.toStringAsFixed(2)} g/cm³'),
                onTap: () => p.setAlloyGrade(g),
                trailing: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    IconButton(
                      icon: const Icon(Icons.edit_outlined, size: 18),
                      tooltip: '编辑',
                      onPressed: () =>
                          _showGradeDialog(context, p, oldName: g.name),
                    ),
                    IconButton(
                      icon: const Icon(Icons.delete_outline, size: 18),
                      tooltip: '删除',
                      onPressed: () => p.removeAlloyGrade(g.name),
                    ),
                  ],
                ),
              ),
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton.icon(
                onPressed: () => _showGradeDialog(context, p),
                icon: const Icon(Icons.add, size: 18),
                label: const Text('添加牌号'),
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
    AlloyGrade? existing;
    if (oldName != null) {
      for (final g in p.alloyGrades) {
        if (g.name == oldName) {
          existing = g;
          break;
        }
      }
    }
    final nameCtrl = TextEditingController(text: existing?.name ?? '');
    final densityCtrl = TextEditingController(
      text: (existing?.density ?? 4.51).toString(),
    );

    final ok = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(oldName == null ? '添加牌号' : '编辑牌号'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: nameCtrl,
              autofocus: true,
              decoration: const InputDecoration(
                labelText: '名称',
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: densityCtrl,
              keyboardType: const TextInputType.numberWithOptions(
                decimal: true,
              ),
              decoration: const InputDecoration(
                labelText: '密度 (g/cm³)',
                border: OutlineInputBorder(),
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
