import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../app_info.dart';
import '../models/forging_provider.dart';
import '../theme/app_constants.dart';
import '../theme/app_experience.dart';
import '../theme/design_tokens.dart';
import '../widgets/app_text_field.dart';
import '../widgets/settings_widgets.dart';
import 'grade_page.dart';

class SettingsPage extends StatelessWidget {
  const SettingsPage({super.key});

  @override
  Widget build(BuildContext context) {
    final p = context.watch<ForgingProvider>();

    if (!p.settingsLoaded) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }

    // 点击页面空白处时取消输入焦点。
    return GestureDetector(
      behavior: HitTestBehavior.translucent,
      onTap: () => FocusManager.instance.primaryFocus?.unfocus(),
      child: Scaffold(
        appBar: AppBar(title: const Text('设置')),
        body: SafeArea(
          bottom: false,
          child: ListView(
            padding: EdgeInsets.fromLTRB(
              kPagePadding,
              kSpace4,
              kPagePadding,
              MediaQuery.viewPaddingOf(context).bottom +
                  kFloatingNavClearance,
            ),
            children: [
              // 当前只提供浅色主题，深色适配完成后再开放主题模式选择。

              _section(
                title: '主题色',
                child: _ThemeColorPicker(
                  options: p.themeColorOptions,
                  selected: p.themeColorName,
                  onChanged: (name) => p.setThemeColor(name),
                  onAdd: () => _showAddThemeColor(context, p),
                  onDelete: (o) => p.removeThemeColor(o.name),
                ),
              ),

              _section(
                title: '动效与反馈',
                child: Column(
                  children: [
                    _SwitchRow(
                      icon: Icons.animation,
                      title: '界面动画',
                      subtitle: '关闭后页面切换、面板与选择动画立即完成',
                      value: p.animationsEnabled,
                      onChanged: (v) {
                        AppExperience.of(context).light();
                        p.setAnimationsEnabled(v);
                      },
                    ),
                    const Divider(height: 1),
                    _SwitchRow(
                      icon: Icons.vibration,
                      title: '触觉反馈',
                      subtitle: '按键、切换与拖动时的震动',
                      value: p.hapticsEnabled,
                      onChanged: (v) {
                        AppExperience.of(context).light();
                        p.setHapticsEnabled(v);
                      },
                    ),
                  ],
                ),
              ),

              _section(
                title: '滑动调节步长 (mm)',
                child: SegmentedToggle<int>(
                  value: p.sliderStep,
                  options: const [1, 2, 5, 10],
                  labelFormatter: (v) => '$v',
                  onChanged: (v) => p.setSliderStep(v),
                ),
              ),

              _section(
                title: '显示精度 / 取整 (mm)',
                caption: '0.1 时尺寸保留 1 位小数（小键盘可输入小数点）；1/5/10 时按整数取整',
                child: SegmentedToggle<double>(
                  value: p.displayPrecision,
                  options: const [0.1, 1, 5, 10],
                  labelFormatter: (v) =>
                      v < 1 ? v.toStringAsFixed(1) : v.toStringAsFixed(0),
                  onChanged: (v) => p.setDisplayPrecision(v),
                ),
              ),

              _section(
                title: '重量显示单位',
                caption: '只影响只读重量（净重、毛坯摘要）：自动时小于 1 kg 用 g；输入框单位仍由重量旁的 kg/g 胶囊切换',
                child: SegmentedToggle<WeightDisplayMode>(
                  value: p.weightDisplayMode,
                  options: const [
                    WeightDisplayMode.auto,
                    WeightDisplayMode.kg,
                    WeightDisplayMode.g,
                  ],
                  labelFormatter: (m) => switch (m) {
                    WeightDisplayMode.auto => '自动',
                    WeightDisplayMode.kg => 'kg',
                    WeightDisplayMode.g => 'g',
                  },
                  onChanged: (v) => p.setWeightDisplayMode(v),
                ),
              ),

              _section(
                title: '变形量计算方式',
                caption: '截面变化率：镦/拔均按（原面积−新面积）/原面积；'
                    '锻造惯例：镦粗按高度压缩率、拔长按截面收缩率',
                child: SegmentedToggle<DeformationMode>(
                  value: p.deformationMode,
                  options: const [
                    DeformationMode.areaChange,
                    DeformationMode.forgingConvention,
                  ],
                  labelFormatter: (m) => switch (m) {
                    DeformationMode.areaChange => '截面变化率',
                    DeformationMode.forgingConvention => '锻造惯例',
                  },
                  onChanged: (v) => p.setDeformationMode(v),
                ),
              ),

              _section(
                title: '方坯高径比分母',
                caption: '圆柱始终用直径；方坯可选等效直径（同面积圆的直径）或直接用边长',
                child: SegmentedToggle<AspectRatioMode>(
                  value: p.aspectRatioMode,
                  options: const [
                    AspectRatioMode.equivalentDiameter,
                    AspectRatioMode.sideLength,
                  ],
                  labelFormatter: (m) => switch (m) {
                    AspectRatioMode.equivalentDiameter => '等效直径',
                    AspectRatioMode.sideLength => '边长',
                  },
                  onChanged: (v) => p.setAspectRatioMode(v),
                ),
              ),

              const SizedBox(height: 18),
              _NavRow(
                icon: Icons.science_outlined,
                title: '牌号管理',
                subtitle: '添加、编辑、删除牌号及密度',
                onTap: () => Navigator.of(context).push(
                  MaterialPageRoute<void>(builder: (_) => const GradePage()),
                ),
              ),
              const Divider(height: 1),
              _NavRow(
                icon: Icons.info_outline,
                title: '关于 TiForge',
                subtitle: '钛合金锻造镦拔计算器',
                onTap: () => _showAbout(context),
              ),
              const SizedBox(height: 16),
            ],
          ),
        ),
      ),
    );
  }

  /// 设置分区：标题 + 控件 + 说明，底部用一条横线分隔；内容不再包卡片。
  Widget _section({
    required String title,
    required Widget child,
    String? caption,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SizedBox(height: 18),
        _sectionHeader(title),
        child,
        if (caption != null) ...[
          const SizedBox(height: 8),
          Text(
            caption,
            style: AppTextStyles.caption.copyWith(
              color: AppPalette.inkTertiary,
              height: 1.4,
            ),
          ),
        ],
        const SizedBox(height: 14),
        const Divider(height: 1),
      ],
    );
  }

  Widget _sectionHeader(String title) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Text(
        title,
        style: AppTextStyles.sectionTitle.copyWith(
          color: Colors.black,
        ),
      ),
    );
  }

  void _showAbout(BuildContext context) {
    showAboutDialog(
      context: context,
      applicationIcon: const FlutterLogo(size: 50),
      applicationName: 'TiForge',
      applicationVersion: kAppVersion,
      applicationLegalese: '© 2026 TiForge',
      children: [
        const SizedBox(height: kSpace12),
        const Text(
          '钛合金锻造镦拔计算器\n感谢使用',
          style: TextStyle(fontSize: 13, height: 1.5),
        ),
        const Divider(height: kSpace24),
        const Row(
          children: [
            Icon(Icons.person, size: 18, color: AppPalette.inkTertiary),
            SizedBox(width: kSpace8),
            Text(
              '软件作者：',
              style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
            ),
            Text('jiayu', style: TextStyle(fontSize: 13)),
          ],
        ),
        const SizedBox(height: kSpace8),
        const Row(
          children: [
            Icon(Icons.email, size: 18, color: AppPalette.inkTertiary),
            SizedBox(width: kSpace8),
            Text(
              '联系方式：',
              style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
            ),
            Text('vme50@tiforge.kfc', style: TextStyle(fontSize: 13)),
          ],
        ),
      ],
    );
  }

  Future<void> _showAddThemeColor(
    BuildContext context,
    ForgingProvider p,
  ) {
    return showDialog<void>(
      context: context,
      barrierColor: AppPalette.ink.withValues(alpha: .28),
      builder: (_) => _AddThemeColorDialog(
        initialName: p.nextThemeColorName,
        onSubmit: (name, color) =>
            p.addThemeColor(name: name, color: color),
      ),
    );
  }
}

class _SwitchRow extends StatelessWidget {
  final IconData icon;
  final String title;
  final String subtitle;
  final bool value;
  final ValueChanged<bool> onChanged;

  const _SwitchRow({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.value,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 66,
      child: Row(
        children: [
          Icon(icon, size: 20, color: AppPalette.inkSecondary),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: AppTextStyles.body),
                const SizedBox(height: 2),
                Text(
                  subtitle,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppTextStyles.caption.copyWith(
                    color: AppPalette.inkTertiary,
                  ),
                ),
              ],
            ),
          ),
          Switch.adaptive(
            value: value,
            onChanged: onChanged,
          ),
        ],
      ),
    );
  }
}

class _NavRow extends StatelessWidget {
  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  const _NavRow({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      child: SizedBox(
        height: 64,
        child: Padding(
          padding: EdgeInsets.zero,
          child: Row(
            children: [
              Icon(icon, size: 20, color: AppPalette.inkSecondary),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(title, style: AppTextStyles.body),
                    const SizedBox(height: 2),
                    Text(
                      subtitle,
                      style: AppTextStyles.caption.copyWith(
                        color: AppPalette.inkTertiary,
                      ),
                    ),
                  ],
                ),
              ),
              const Icon(
                Icons.chevron_right,
                size: 20,
                color: AppPalette.inkTertiary,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ThemeColorPicker extends StatelessWidget {
  final List<ThemeColorOption> options;
  final String selected;
  final ValueChanged<String> onChanged;
  final VoidCallback onAdd;
  final ValueChanged<ThemeColorOption> onDelete;

  const _ThemeColorPicker({
    required this.options,
    required this.selected,
    required this.onChanged,
    required this.onAdd,
    required this.onDelete,
  });

  @override
  Widget build(BuildContext context) {
    return Wrap(
      spacing: 14,
      runSpacing: 14,
      children: [
        for (final option in options) _swatch(context, option),
        _addTile(context),
      ],
    );
  }

  Widget _swatch(BuildContext context, ThemeColorOption option) {
    final cs = Theme.of(context).colorScheme;
    final isSelected = option.name == selected;

    return Builder(
      builder: (swatchContext) => GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () {
          AppExperience.of(swatchContext).light();
          onChanged(option.name);
        },
        onLongPress: options.length > 1
            ? () => _showDeleteBubble(swatchContext, option)
            : null,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 34,
              height: 34,
              decoration: BoxDecoration(
                color: option.seed,
                shape: BoxShape.circle,
                border: isSelected
                    ? Border.all(color: cs.primary, width: 2)
                    : Border.all(color: AppPalette.hairlineStrong),
              ),
              child: isSelected
                  ? Icon(
                      Icons.check,
                      size: 18,
                      color: option.seed.computeLuminance() > .55
                          ? AppPalette.ink
                          : Colors.white,
                    )
                  : null,
            ),
            const SizedBox(height: 4),
            SizedBox(
              width: 52,
              child: Text(
                option.name,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                textAlign: TextAlign.center,
                style: AppTextStyles.label.copyWith(
                  fontWeight: isSelected
                      ? FontWeight.w600
                      : FontWeight.w400,
                  color: isSelected
                      ? cs.primary
                      : AppPalette.inkSecondary,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _addTile(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onAdd,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 34,
            height: 34,
            decoration: BoxDecoration(
              color: AppPalette.surface,
              shape: BoxShape.circle,
              border: Border.all(color: AppPalette.hairlineStrong),
            ),
            child: const Icon(
              Icons.add,
              size: 18,
              color: AppPalette.inkSecondary,
            ),
          ),
          const SizedBox(height: 4),
          SizedBox(
            width: 52,
            child: Text(
              '添加',
              textAlign: TextAlign.center,
              style: AppTextStyles.label.copyWith(
                color: AppPalette.inkSecondary,
              ),
            ),
          ),
        ],
      ),
    );
  }

  /// 长按颜色：在上方弹出只含“删除”的小气泡。
  void _showDeleteBubble(
    BuildContext swatchContext,
    ThemeColorOption option,
  ) {
    final box = swatchContext.findRenderObject() as RenderBox?;
    if (box == null || !box.hasSize) return;
    final overlay = Overlay.of(swatchContext);
    final topLeft = box.localToGlobal(Offset.zero);
    final size = box.size;
    final screen = MediaQuery.sizeOf(swatchContext);
    final baseStyle = DefaultTextStyle.of(swatchContext).style;
    const bubbleWidth = 64.0;
    final left = (topLeft.dx + size.width / 2 - bubbleWidth / 2).clamp(
      8.0,
      screen.width - bubbleWidth - 8.0,
    );
    late OverlayEntry entry;
    entry = OverlayEntry(
      builder: (ctx) => Stack(
        children: [
          Positioned.fill(
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: () => entry.remove(),
            ),
          ),
          Positioned(
            left: left,
            top: topLeft.dy - 42,
            width: bubbleWidth,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: () {
                    entry.remove();
                    onDelete(option);
                  },
                  child: Container(
                    height: 28,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: AppPalette.ink,
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Text(
                      '删除',
                      style: baseStyle.copyWith(
                        fontSize: 12,
                        color: Colors.white,
                      ),
                    ),
                  ),
                ),
                Transform.rotate(
                  angle: math.pi / 4,
                  child: Container(
                    width: 8,
                    height: 8,
                    color: AppPalette.ink,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
    overlay.insert(entry);
  }
}

/// 添加主题色：名称 + 调色板 + 十六进制输入。
class _AddThemeColorDialog extends StatefulWidget {
  final String initialName;
  final bool Function(String name, Color color) onSubmit;

  const _AddThemeColorDialog({
    required this.initialName,
    required this.onSubmit,
  });

  @override
  State<_AddThemeColorDialog> createState() => _AddThemeColorDialogState();
}

class _AddThemeColorDialogState extends State<_AddThemeColorDialog> {
  static const List<Color> _palette = [
    Color(0xFF2F6E91),
    Color(0xFF3E8DBE),
    Color(0xFF4A9FD4),
    Color(0xFF26736D),
    Color(0xFF3B7A4A),
    Color(0xFF7A8B3B),
    Color(0xFFC4703F),
    Color(0xFFB54545),
    Color(0xFFC2617A),
    Color(0xFF6C4F8C),
    Color(0xFF42528C),
    Color(0xFF4A5B66),
  ];

  late final TextEditingController _nameCtrl;
  late final TextEditingController _hexCtrl;
  Color _color = const Color(0xFF3E8DBE);
  String? _error;

  @override
  void initState() {
    super.initState();
    _nameCtrl = TextEditingController(text: widget.initialName);
    _hexCtrl = TextEditingController(text: _hexOf(_color));
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _hexCtrl.dispose();
    super.dispose();
  }

  static String _hexOf(Color color) {
    final value = color.toARGB32() & 0xFFFFFF;
    return '#${value.toRadixString(16).padLeft(6, '0').toUpperCase()}';
  }

  static Color? _parseHex(String raw) {
    var text = raw.trim();
    if (text.startsWith('#')) text = text.substring(1);
    if (text.length != 6) return null;
    final value = int.tryParse(text, radix: 16);
    if (value == null) return null;
    return Color(0xFF000000 | value);
  }

  void _selectColor(Color color) {
    setState(() {
      _color = color;
      _hexCtrl.text = _hexOf(color);
      _error = null;
    });
  }

  void _submit() {
    final name = _nameCtrl.text.trim();
    if (name.isEmpty) {
      setState(() => _error = '请输入颜色名称');
      return;
    }
    final color = _parseHex(_hexCtrl.text);
    if (color == null) {
      setState(() => _error = '请输入 6 位十六进制颜色，如 #1A68B2');
      return;
    }
    if (!widget.onSubmit(name, color)) {
      setState(() => _error = '名称或颜色已存在');
      return;
    }
    Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;

    return AlertDialog(
      title: const Text('添加主题色'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  width: 36,
                  height: 36,
                  decoration: BoxDecoration(
                    color: _color,
                    shape: BoxShape.circle,
                    border: Border.all(color: AppPalette.hairlineStrong),
                  ),
                ),
                const SizedBox(width: 10),
                Text(
                  _hexOf(_color),
                  style: AppTextStyles.numeric(size: 13),
                ),
              ],
            ),
            const SizedBox(height: 14),
            Wrap(
              spacing: 10,
              runSpacing: 10,
              children: [
                for (final color in _palette) _paletteDot(cs, color),
              ],
            ),
            const SizedBox(height: 14),
            AppTextField(
              label: '名称',
              controller: _nameCtrl,
            ),
            const SizedBox(height: 10),
            AppTextField(
              label: '十六进制 (#RRGGBB)',
              controller: _hexCtrl,
              onChanged: (value) {
                final parsed = _parseHex(value);
                if (parsed != null) {
                  setState(() {
                    _color = parsed;
                    _error = null;
                  });
                }
              },
            ),
            if (_error != null) ...[
              const SizedBox(height: 8),
              Text(
                _error!,
                style: AppTextStyles.caption.copyWith(color: cs.error),
              ),
            ],
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('取消'),
        ),
        FilledButton(
          onPressed: _submit,
          child: const Text('添加'),
        ),
      ],
    );
  }

  Widget _paletteDot(ColorScheme cs, Color color) {
    final selected = (color.toARGB32() & 0xFFFFFF) ==
        (_color.toARGB32() & 0xFFFFFF);
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () => _selectColor(color),
      child: Container(
        width: 26,
        height: 26,
        decoration: BoxDecoration(
          color: color,
          shape: BoxShape.circle,
          border: selected
              ? Border.all(color: cs.primary, width: 2)
              : Border.all(color: AppPalette.hairlineStrong),
        ),
        child: selected
            ? Icon(
                Icons.check,
                size: 14,
                color: color.computeLuminance() > .55
                    ? AppPalette.ink
                    : Colors.white,
              )
            : null,
      ),
    );
  }
}