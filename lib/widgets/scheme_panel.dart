import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../models/calculation_scheme.dart';
import '../models/forging_provider.dart';
import '../theme/app_constants.dart';

/// 计算方案侧边栏面板：从左侧滑出的纵向列表（由外层 AppShell 负责滑入/滑出与遮罩）。
///
/// - 点击方案：载入并成为当前方案
/// - 长按方案：就近弹出菜单（重命名 / 另存为（复制）/ 删除）
/// - 底部：新建空白方案、把当前计算内容保存为新方案
/// - 任何"完成"操作后通过 [onClose] 通知外层收起面板
class SchemePanel extends StatelessWidget {
  const SchemePanel({super.key, required this.onClose});

  /// 面板需要收起时的回调（载入/保存/新建后）。
  final VoidCallback onClose;

  @override
  Widget build(BuildContext context) {
    final p = context.watch<ForgingProvider>();
    final cs = Theme.of(context).colorScheme;
    final schemes = p.schemes;

    return SafeArea(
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
                      // Builder 获取条目自身 context，用于就近弹出菜单
                      return Builder(
                        builder: (tileContext) => ListTile(
                          dense: true,
                          leading: Icon(
                            isCurrent ? Icons.bookmark : Icons.bookmark_border,
                            size: 20,
                            color: isCurrent
                                ? cs.primary
                                : cs.onSurfaceVariant,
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
                            _summary(scheme, p.displayPrecision),
                            style: const TextStyle(fontSize: 11),
                          ),
                          onTap: () {
                            p.loadScheme(scheme.name);
                            onClose();
                          },
                          onLongPress: () =>
                              _showActions(tileContext, p, scheme),
                        ),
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
                    onClose();
                  },
                ),
                const SizedBox(width: kSpace4),
                IconButton(
                  tooltip: '保存当前内容为新方案',
                  icon: const Icon(Icons.save_outlined),
                  onPressed: () {
                    p.saveCurrentAsNewScheme();
                    onClose();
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
    );
  }

  String _summary(CalculationScheme s, double precision) {
    final shape = s.shapeType == ShapeType.square ? '方坯' : '圆坯';
    final dim = s.sideOrDiameter > 0 && s.length > 0
        ? '${formatDimension(s.sideOrDiameter, precision)}×${formatDimension(s.length, precision)}'
        : '空';
    return '$shape $dim · ${s.steps.length} 步 · ${s.gradeName}';
  }

  /// 长按条目后在条目附近弹出小菜单（重命名/另存为/删除）。
  Future<void> _showActions(
    BuildContext tileContext,
    ForgingProvider p,
    CalculationScheme scheme,
  ) async {
    final box = tileContext.findRenderObject() as RenderBox?;
    if (box == null || !box.hasSize) return;
    final overlay =
        Overlay.of(tileContext).context.findRenderObject() as RenderBox?;
    if (overlay == null) return;

    final action = await showMenu<String>(
      context: tileContext,
      position: RelativeRect.fromRect(
        Rect.fromPoints(
          box.localToGlobal(Offset.zero),
          box.localToGlobal(box.size.bottomRight(Offset.zero)),
        ),
        Offset.zero & overlay.size,
      ),
      items: const [
        PopupMenuItem(
          value: 'rename',
          child: _MenuItem(
            icon: Icons.drive_file_rename_outline,
            label: '重命名',
          ),
        ),
        PopupMenuItem(
          value: 'duplicate',
          child: _MenuItem(icon: Icons.copy_outlined, label: '另存为'),
        ),
        PopupMenuItem(
          value: 'delete',
          child: _MenuItem(icon: Icons.delete_outline, label: '删除'),
        ),
      ],
    );

    switch (action) {
      case 'rename':
        if (tileContext.mounted) _showRenameDialog(tileContext, p, scheme);
      case 'duplicate':
        p.duplicateScheme(scheme.name);
      case 'delete':
        if (tileContext.mounted) _confirmDelete(tileContext, p, scheme);
    }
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

/// 弹出菜单项：图标 + 文字。
class _MenuItem extends StatelessWidget {
  const _MenuItem({required this.icon, required this.label});

  final IconData icon;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Icon(icon, size: 20),
        const SizedBox(width: kSpace12),
        Text(label),
      ],
    );
  }
}
