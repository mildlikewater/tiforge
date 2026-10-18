import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../app_info.dart';
import '../models/forging_provider.dart';
import '../theme/app_constants.dart';
import '../theme/app_experience.dart';
import '../theme/design_tokens.dart';
import '../widgets/settings_widgets.dart';
import 'grade_page.dart';

class SettingsPage extends StatefulWidget {
  const SettingsPage({super.key});

  @override
  State<SettingsPage> createState() => _SettingsPageState();
}

class _SettingsPageState extends State<SettingsPage> {
  final _densityCtrl = TextEditingController();
  final _densityFocus = FocusNode();
  bool _densityError = false;
  late final ForgingProvider _provider;

  @override
  void initState() {
    super.initState();
    _provider = context.read<ForgingProvider>();
    _provider.addListener(_onProviderChange);
    _syncDensity();
    _densityFocus.addListener(_syncAfterFocusChange);
  }

  @override
  void dispose() {
    _provider.removeListener(_onProviderChange);
    _densityCtrl.dispose();
    _densityFocus.dispose();
    super.dispose();
  }

  void _onProviderChange() {
    if (!mounted) return;
    _syncDensity();
  }

  void _syncAfterFocusChange() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _syncDensity();
    });
  }

  void _syncDensity() {
    if (!_densityFocus.hasFocus) {
      _densityError = false;
      _densityCtrl.text = _provider.density.toString();
    }
  }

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

              _group(
                title: '主题色',
                child: _ThemeColorPicker(
                  selected: p.themeColorName,
                  onChanged: (name) => p.setThemeColor(name),
                ),
              ),

              _group(
                title: '动效与反馈',
                child: Column(
                  children: [
                    _SwitchRow(
                      icon: Icons.animation,
                      title: '界面动画',
                      subtitle: '关闭后页面切换、面板与选择动画立即完成',
                      value: p.animationsEnabled,
                      onChanged: (v) => p.setAnimationsEnabled(v),
                    ),
                    const Divider(height: 1),
                    _SwitchRow(
                      icon: Icons.vibration,
                      title: '触觉反馈',
                      subtitle: '按键、切换与拖动时的震动',
                      value: p.hapticsEnabled,
                      onChanged: (v) => p.setHapticsEnabled(v),
                    ),
                  ],
                ),
              ),

              _group(
                title: '滑动调节步长 (mm)',
                child: SegmentedToggle<int>(
                  value: p.sliderStep,
                  options: const [1, 2, 5, 10],
                  labelFormatter: (v) => '$v',
                  onChanged: (v) => p.setSliderStep(v),
                ),
              ),

              _group(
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

              _group(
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

              _group(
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

              _group(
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

              _group(
                title: '密度调整',
                child: Align(
                  alignment: Alignment.centerLeft,
                  child: SizedBox(
                    width: 168,
                    child: _densityTile(p),
                  ),
                ),
              ),

              const SizedBox(height: 20),

              Container(
                decoration: appCardDecoration(),
                child: Column(
                  children: [
                    _NavRow(
                      icon: Icons.science_outlined,
                      title: '牌号管理',
                      subtitle: '添加、编辑、删除牌号及密度',
                      onTap: () => Navigator.of(context).push(
                        MaterialPageRoute<void>(
                          builder: (_) => const GradePage(),
                        ),
                      ),
                    ),
                    const Divider(height: 1),
                    _NavRow(
                      icon: Icons.info_outline,
                      title: '关于 TiForge',
                      subtitle: '钛合金锻造镦拔计算器',
                      onTap: () => _showAbout(context),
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

  Widget _group({
    required String title,
    required Widget child,
    String? caption,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _sectionHeader(title),
        Container(
          padding: const EdgeInsets.all(kCardPadding),
          decoration: appCardDecoration(),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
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
            ],
          ),
        ),
        const SizedBox(height: 20),
      ],
    );
  }

  Widget _sectionHeader(String title) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Text(
        title,
        style: AppTextStyles.sectionTitle.copyWith(
          color: AppPalette.inkTertiary,
        ),
      ),
    );
  }

  Widget _densityTile(ForgingProvider p) {
    final cs = Theme.of(context).colorScheme;
    return Container(
      height: kTileHeight,
      padding: const EdgeInsets.symmetric(horizontal: kSpace10),
      decoration: appTileDecoration(
        cs.primary,
        rejected: _densityError,
        error: cs.error,
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            '密度',
            style: AppTextStyles.label.copyWith(
              color: _densityError ? cs.error : AppPalette.inkSecondary,
            ),
          ),
          const SizedBox(height: 2),
          Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Expanded(
                child: TextField(
                  controller: _densityCtrl,
                  focusNode: _densityFocus,
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                  ),
                  style: AppTextStyles.value(
                    size: 18,
                    color: _densityError ? cs.error : AppPalette.ink,
                  ),
                  decoration: const InputDecoration(
                    isDense: true,
                    contentPadding: EdgeInsets.zero,
                    border: InputBorder.none,
                  ),
                  onChanged: (v) {
                    final d = double.tryParse(v);
                    if (d == null || d <= 0 || d >= 20) {
                      setState(() => _densityError = v.isNotEmpty);
                      return;
                    }
                    setState(() => _densityError = false);
                    p.setDensity(d);
                  },
                ),
              ),
              Text(
                'g/cm³',
                style: AppTextStyles.label.copyWith(
                  fontSize: 9,
                  color: AppPalette.inkTertiary,
                ),
              ),
            ],
          ),
        ],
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
          padding: const EdgeInsets.symmetric(horizontal: kCardPadding),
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
  final String selected;
  final ValueChanged<String> onChanged;

  const _ThemeColorPicker({required this.selected, required this.onChanged});

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;

    return Wrap(
      spacing: 14,
      runSpacing: 14,
      children: [
        for (final o in kThemeColorOptions)
          GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: () {
              AppExperience.of(context).light();
              onChanged(o.name);
            },
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 34,
                  height: 34,
                  decoration: BoxDecoration(
                    color: o.seed,
                    shape: BoxShape.circle,
                    border: selected == o.name
                        ? Border.all(color: cs.primary, width: 2)
                        : Border.all(color: AppPalette.hairlineStrong),
                  ),
                  child: selected == o.name
                      ? Icon(
                          Icons.check,
                          size: 18,
                          color: o.seed.computeLuminance() > .55
                              ? AppPalette.ink
                              : Colors.white,
                        )
                      : null,
                ),
                const SizedBox(height: 4),
                Text(
                  o.name,
                  style: AppTextStyles.label.copyWith(
                    fontWeight: selected == o.name
                        ? FontWeight.w600
                        : FontWeight.w400,
                    color: selected == o.name
                        ? cs.primary
                        : AppPalette.inkSecondary,
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }
}
