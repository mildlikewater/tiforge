import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/calculation_scheme.dart';
import '../models/forging_provider.dart';
import '../theme/app_constants.dart';
import '../theme/app_experience.dart';
import '../theme/design_tokens.dart';
import 'app_text_field.dart';

/// 计算方案侧边栏面板：从左侧滑出的纵向列表（由外层 AppShell 负责滑入/滑出与遮罩）。
///
/// - 点击方案：载入并成为当前方案
/// - 长按方案：就近弹出菜单（重命名 / 另存为（复制）/ 删除）
/// - 底部：新建空白方案、把当前计算内容保存为新方案
/// - 任何“完成”操作后通过 [onClose] 通知外层收起面板
class SchemePanel extends StatelessWidget {
  const SchemePanel({super.key, required this.onClose});

  /// 面板需要收起时的回调（载入/保存/新建后）。
  final VoidCallback onClose;

  @override
  Widget build(BuildContext context) {
    final p = context.watch<ForgingProvider>();
    final cs = Theme.of(context).colorScheme;
    final schemes = p.schemes;

    return Material(
      color: AppPalette.page,
      child: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(kPagePadding, kSpace8, 8, 10),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          '计算方案',
                          style: AppTextStyles.pageTitle,
                        ),
                        const SizedBox(height: 2),
                        Text(
                          p.hasCurrentScheme
                              ? '当前：${p.currentSchemeName}（编辑自动保存）'
                              : '载入一个方案，或保存当前计算',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: AppTextStyles.caption.copyWith(
                            color: AppPalette.inkTertiary,
                          ),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    tooltip: '收起',
                    onPressed: onClose,
                    icon: const Icon(
                      Icons.close,
                      size: 20,
                      color: AppPalette.inkSecondary,
                    ),
                  ),
                ],
              ),
            ),
            Expanded(
              child: schemes.isEmpty
                  ? Center(
                      child: Text(
                        '暂无方案\n点底部按钮，将当前计算保存为新方案',
                        textAlign: TextAlign.center,
                        style: AppTextStyles.body.copyWith(
                          color: AppPalette.inkTertiary,
                          height: 1.5,
                        ),
                      ),
                    )
                  : ListView.separated(
                      padding: const EdgeInsets.fromLTRB(
                        kPagePadding,
                        4,
                        kPagePadding,
                        12,
                      ),
                      itemCount: schemes.length,
                      separatorBuilder: (_, _) => const SizedBox(height: 8),
                      itemBuilder: (context, index) {
                        final scheme = schemes[index];
                        final isCurrent =
                            scheme.name == p.currentSchemeName;
                        // Builder 获取条目自身 context，用于就近弹出菜单
                        return Builder(
                          builder: (tileContext) => _SchemeCard(
                            scheme: scheme,
                            summary: _summary(scheme, p.displayPrecision),
                            current: isCurrent,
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
            Container(
              decoration: const BoxDecoration(
                border: Border(
                  top: BorderSide(color: AppPalette.hairline),
                ),
              ),
              padding: const EdgeInsets.fromLTRB(
                kPagePadding,
                10,
                kPagePadding,
                10,
              ),
              child: Row(
                children: [
                  Expanded(
                    child: SizedBox(
                      height: 42,
                      child: OutlinedButton.icon(
                        onPressed: () {
                          p.createBlankScheme();
                          onClose();
                        },
                        icon: const Icon(Icons.add, size: 18),
                        label: const Text('新建空白'),
                        style: OutlinedButton.styleFrom(
                          foregroundColor: AppPalette.inkSecondary,
                          side: const BorderSide(color: AppPalette.hairlineStrong),
                          shape: RoundedRectangleBorder(
                            borderRadius:
                                BorderRadius.circular(kRadiusControl),
                          ),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: SizedBox(
                      height: 42,
                      child: FilledButton.icon(
                        onPressed: () {
                          p.saveCurrentAsNewScheme();
                          onClose();
                        },
                        icon: const Icon(Icons.save_outlined, size: 18),
                        label: const Text('保存当前'),
                        style: FilledButton.styleFrom(
                          backgroundColor: appTint(cs.primary),
                          foregroundColor: cs.primary,
                          side: BorderSide(color: cs.primary),
                          elevation: 0,
                          shape: RoundedRectangleBorder(
                            borderRadius:
                                BorderRadius.circular(kRadiusControl),
                          ),
                        ),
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

    final experience = AppExperience.of(tileContext);

    final action = await showMenu<String>(
      context: tileContext,
      popUpAnimationStyle: AnimationStyle(
        duration: experience.motion(
          tileContext,
          const Duration(milliseconds: 110),
        ),
        reverseDuration: experience.motion(
          tileContext,
          const Duration(milliseconds: 80),
        ),
        curve: Curves.easeOutCubic,
        reverseCurve: Curves.easeInCubic,
      ),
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
          height: 44,
          child: _MenuItem(
            icon: Icons.drive_file_rename_outline,
            label: '重命名',
          ),
        ),
        PopupMenuItem(
          value: 'duplicate',
          height: 44,
          child: _MenuItem(icon: Icons.copy_outlined, label: '另存为'),
        ),
        PopupMenuItem(
          value: 'delete',
          height: 44,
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
      barrierColor: AppPalette.ink.withValues(alpha: .28),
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
      barrierColor: AppPalette.ink.withValues(alpha: .28),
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

class _SchemeCard extends StatelessWidget {
  final CalculationScheme scheme;
  final String summary;
  final bool current;
  final VoidCallback onTap;
  final VoidCallback onLongPress;

  const _SchemeCard({
    required this.scheme,
    required this.summary,
    required this.current,
    required this.onTap,
    required this.onLongPress,
  });

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;

    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        onLongPress: onLongPress,
        borderRadius: BorderRadius.circular(kRadiusControl),
        child: Container(
          padding: const EdgeInsets.symmetric(
            horizontal: kCardPadding,
            vertical: 10,
          ),
          decoration: BoxDecoration(
            color: current ? appTint(cs.primary, .06) : AppPalette.surface,
            borderRadius: BorderRadius.circular(kRadiusControl),
            border: Border.all(
              color: current ? cs.primary : AppPalette.hairline,
              width: current ? 1.2 : 1,
            ),
          ),
          child: Row(
            children: [
              Icon(
                current ? Icons.bookmark : Icons.bookmark_border,
                size: 18,
                color: current ? cs.primary : AppPalette.inkTertiary,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            scheme.name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: AppTextStyles.body.copyWith(
                              fontWeight: FontWeight.w600,
                              color: current ? cs.primary : AppPalette.ink,
                            ),
                          ),
                        ),
                        if (current)
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 6,
                              vertical: 1,
                            ),
                            decoration: BoxDecoration(
                              color: appTint(cs.primary),
                              borderRadius:
                                  BorderRadius.circular(kRadiusChip),
                            ),
                            child: Text(
                              '当前',
                              style: AppTextStyles.label.copyWith(
                                fontSize: 9,
                                color: cs.primary,
                              ),
                            ),
                          ),
                      ],
                    ),
                    const SizedBox(height: 2),
                    Text(
                      summary,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppTextStyles.caption.copyWith(
                        color: AppPalette.inkTertiary,
                        fontFeatures: AppTextStyles.tabular,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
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
      content: AppTextField(
        label: '方案名称',
        controller: _ctrl,
        autofocus: true,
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
        Icon(icon, size: 18, color: AppPalette.inkSecondary),
        const SizedBox(width: 12),
        Text(label, style: AppTextStyles.body),
      ],
    );
  }
}
