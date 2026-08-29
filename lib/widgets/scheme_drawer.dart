import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../models/calculation_scheme.dart';
import '../models/forging_provider.dart';
import '../theme/app_constants.dart';

/// 计算方案抽屉：从左侧滑出的纵向列表。
///
/// - 点击方案：载入并成为当前方案
/// - 长按方案：重命名 / 另存为（复制）/ 删除
/// - 底部：新建空白方案、把当前计算内容保存为新方案
class SchemeDrawer extends StatelessWidget {
  const SchemeDrawer({super.key});

  @override
  Widget build(BuildContext context) {
    final p = context.watch<ForgingProvider>();
    final cs = Theme.of(context).colorScheme;
    final schemes = p.schemes;

    return Drawer(
      width: 300,
      child: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(kSpace16, kSpace16, kSpace16, kSpace8),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    '计算方案',
                    style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
                  ),
                  const SizedBox(height: kSpace4),
                  Text(
                    p.hasCurrentScheme
                        ? '当前：${p.currentSchemeName}（编辑自动保存）'
                        : '载入一个方案，或保存当前计算',
                    style: TextStyle(fontSize: 12, color: cs.onSurfaceVariant),
                  ),
                ],
              ),
            ),
            const Divider(height: 1),
            Expanded(
              child: schemes.isEmpty
                  ? Center(
                      child: Text(
                        '暂无方案\n点底部保存图标，将当前计算保存为新方案',
                        textAlign: TextAlign.center,
                        style: TextStyle(fontSize: 13, color: cs.onSurfaceVariant),
                      ),
                    )
                  : ListView.builder(
                      itemCount: schemes.length,
                      itemBuilder: (context, index) {
                        final scheme = schemes[index];
                        final isCurrent = scheme.name == p.currentSchemeName;
                        return ListTile(
                          dense: true,
                          leading: Icon(
                            isCurrent ? Icons.bookmark : Icons.bookmark_border,
                            size: 20,
                            color: isCurrent ? cs.primary : cs.onSurfaceVariant,
                          ),
                          title: Text(
                            scheme.name,
                            style: TextStyle(
                              fontWeight: isCurrent
                                  ? FontWeight.w700
                                  : FontWeight.w400,
                              color: isCurrent ? cs.primary : null,
                            ),
                          ),
                          subtitle: Text(
                            _summary(scheme),
                            style: const TextStyle(fontSize: 11),
                          ),
                          onTap: () {
                            p.loadScheme(scheme.name);
                            Navigator.of(context).pop();
                          },
                          onLongPress: () =>
                              _showActions(context, p, scheme),
                        );
                      },
                    ),
            ),
            const Divider(height: 1),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: kSpace8),
              child: Row(
                children: [
                  IconButton(
                    tooltip: '新建空白方案',
                    icon: const Icon(Icons.add),
                    onPressed: () {
                      p.createBlankScheme();
                      Navigator.of(context).pop();
                    },
                  ),
                  const SizedBox(width: kSpace4),
                  IconButton(
                    tooltip: '保存当前内容为新方案',
                    icon: const Icon(Icons.save_outlined),
                    onPressed: () {
                      p.saveCurrentAsNewScheme();
                      Navigator.of(context).pop();
                    },
                  ),
                  const Spacer(),
                  Text(
                    '${schemes.length} 个方案',
                    style: TextStyle(fontSize: 11, color: cs.onSurfaceVariant),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  String _summary(CalculationScheme s) {
    final shape = s.shapeType == ShapeType.square ? '方坯' : '圆坯';
    final dim = s.sideOrDiameter > 0 && s.length > 0
        ? '${s.sideOrDiameter.toStringAsFixed(0)}×${s.length.toStringAsFixed(0)}'
        : '空';
    return '$shape $dim · ${s.steps.length} 步 · ${s.gradeName}';
  }

  void _showActions(
    BuildContext context,
    ForgingProvider p,
    CalculationScheme scheme,
  ) {
    showModalBottomSheet<void>(
      context: context,
      builder: (sheetContext) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.drive_file_rename_outline),
              title: const Text('重命名'),
              onTap: () {
                Navigator.of(sheetContext).pop();
                _showRenameDialog(context, p, scheme);
              },
            ),
            ListTile(
              leading: const Icon(Icons.copy_outlined),
              title: const Text('另存为'),
              onTap: () {
                Navigator.of(sheetContext).pop();
                p.duplicateScheme(scheme.name);
              },
            ),
            ListTile(
              leading: const Icon(Icons.delete_outline),
              title: const Text('删除'),
              onTap: () {
                Navigator.of(sheetContext).pop();
                _confirmDelete(context, p, scheme);
              },
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _showRenameDialog(
    BuildContext context,
    ForgingProvider p,
    CalculationScheme scheme,
  ) {
    return showDialog<void>(
      context: context,
      builder: (_) => _RenameSchemeDialog(
        initialName: scheme.name,
        onConfirm: (name) => p.renameScheme(scheme.name, name),
      ),
    );
  }

  Future<void> _confirmDelete(
    BuildContext context,
    ForgingProvider p,
    CalculationScheme scheme,
  ) {
    return showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('删除方案'),
        content: Text('确定删除方案"${scheme.name}"吗？此操作不可恢复。'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(),
            child: const Text('取消'),
          ),
          FilledButton(
            onPressed: () {
              Navigator.of(dialogContext).pop();
              p.deleteScheme(scheme.name);
            },
            child: const Text('删除'),
          ),
        ],
      ),
    );
  }
}

class _RenameSchemeDialog extends StatefulWidget {
  const _RenameSchemeDialog({required this.initialName, required this.onConfirm});

  final String initialName;
  final ValueChanged<String> onConfirm;

  @override
  State<_RenameSchemeDialog> createState() => _RenameSchemeDialogState();
}

class _RenameSchemeDialogState extends State<_RenameSchemeDialog> {
  late final TextEditingController _ctrl;

  @override
  void initState() {
    super.initState();
    _ctrl = TextEditingController(text: widget.initialName);
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('重命名方案'),
      content: TextField(
        controller: _ctrl,
        autofocus: true,
        decoration: const InputDecoration(
          labelText: '方案名称',
          border: OutlineInputBorder(),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('取消'),
        ),
        FilledButton(
          onPressed: () {
            final name = _ctrl.text.trim();
            if (name.isEmpty) return;
            widget.onConfirm(name);
            Navigator.of(context).pop();
          },
          child: const Text('确定'),
        ),
      ],
    );
  }
}
