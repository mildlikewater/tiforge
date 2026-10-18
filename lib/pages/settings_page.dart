import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../app_info.dart';
import '../models/forging_provider.dart';
import '../theme/app_constants.dart';
import '../theme/app_experience.dart';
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
    final cs = Theme.of(context).colorScheme;

    if (!p.settingsLoaded) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }

    // 点击页面空白处时取消输入焦点。
    return GestureDetector(
      behavior: HitTestBehavior.translucent,
      onTap: () => FocusManager.instance.primaryFocus?.unfocus(),
      child: Scaffold(
        appBar: AppBar(toolbarHeight: 0, backgroundColor: cs.surface),
        body: SafeArea(
          // 底部不避让：内容延伸到悬浮胶囊下方（配合外层 Scaffold 的
          // extendBody 实现毛玻璃效果），由 ListView 底部 padding 留出净空
          bottom: false,
          child: ListView(
            padding: EdgeInsets.only(
              left: kSpace16,
              right: kSpace16,
              top: kSpace8,
              bottom:
                  MediaQuery.viewPaddingOf(context).bottom +
                  kFloatingNavClearance,
            ),
            children: [
              // Section: Theme Mode
              _sectionHeader('主题模式', cs),
              SegmentedToggle<ThemeModeSetting>(
                value: p.themeModeSetting,
                options: const [
                  ThemeModeSetting.light,
                  ThemeModeSetting.dark,
                  ThemeModeSetting.system,
                ],
                labelFormatter: (m) => switch (m) {
                  ThemeModeSetting.light => '浅色',
                  ThemeModeSetting.dark => '深色',
                  ThemeModeSetting.system => '跟随系统',
                },
                onChanged: (v) => p.setThemeModeSetting(v),
              ),

              const Divider(height: kSpace32),

              // Section: Theme Color
              _sectionHeader('主题色', cs),
              _ThemeColorPicker(
                selected: p.themeColorName,
                onChanged: (name) => p.setThemeColor(name),
              ),

              const Divider(height: kSpace32),

              // Section: Motion & Haptics
              _sectionHeader('动效与反馈', cs),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                dense: true,
                value: p.animationsEnabled,
                onChanged: (v) => p.setAnimationsEnabled(v),
                secondary: const Icon(Icons.animation, size: 20),
                title: const Text('界面动画', style: TextStyle(fontSize: 14)),
                subtitle: const Text(
                  '关闭后页面切换、面板与选择动画立即完成',
                  style: TextStyle(fontSize: 11),
                ),
              ),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                dense: true,
                value: p.hapticsEnabled,
                onChanged: (v) => p.setHapticsEnabled(v),
                secondary: const Icon(Icons.vibration, size: 20),
                title: const Text('触觉反馈', style: TextStyle(fontSize: 14)),
                subtitle: const Text(
                  '按键、切换与拖动时的震动',
                  style: TextStyle(fontSize: 11),
                ),
              ),

              const Divider(height: kSpace32),

              // Section: Slider Step
              _sectionHeader('滑动调节步长 (mm)', cs),
              SegmentedToggle<int>(
                value: p.sliderStep,
                options: const [1, 2, 5, 10],
                labelFormatter: (v) => '$v',
                onChanged: (v) => p.setSliderStep(v),
              ),

              const Divider(height: kSpace32),

              // Section: Display Precision
              _sectionHeader('显示精度 / 取整 (mm)', cs),
              SegmentedToggle<double>(
                value: p.displayPrecision,
                options: const [0.1, 1, 5, 10],
                labelFormatter: (v) =>
                    v < 1 ? v.toStringAsFixed(1) : v.toStringAsFixed(0),
                onChanged: (v) => p.setDisplayPrecision(v),
              ),
              const SizedBox(height: kSpace6),
              Text(
                '0.1 时尺寸保留 1 位小数（小键盘可输入小数点）；1/5/10 时按整数取整',
                style: TextStyle(fontSize: 11, color: cs.onSurfaceVariant),
              ),

              const Divider(height: kSpace32),

              // Section: Weight Display Unit
              _sectionHeader('重量显示单位', cs),
              SegmentedToggle<WeightDisplayMode>(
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
              const SizedBox(height: kSpace6),
              Text(
                '只影响只读重量（净重、毛坯摘要）：自动时小于 1 kg 用 g；输入框单位仍由重量旁的 kg/g 胶囊切换',
                style: TextStyle(fontSize: 11, color: cs.onSurfaceVariant),
              ),

              const Divider(height: kSpace32),

              // Section: Deformation Mode
              _sectionHeader('变形量计算方式', cs),
              SegmentedToggle<DeformationMode>(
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
              const SizedBox(height: kSpace6),
              Text(
                '截面变化率：镦/拔均按（原面积−新面积）/原面积；'
                '锻造惯例：镦粗按高度压缩率、拔长按截面收缩率',
                style: TextStyle(fontSize: 11, color: cs.onSurfaceVariant),
              ),

              const Divider(height: kSpace32),

              // Section: Aspect Ratio Denominator
              _sectionHeader('方坯高径比分母', cs),
              SegmentedToggle<AspectRatioMode>(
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
              const SizedBox(height: kSpace6),
              Text(
                '圆柱始终用直径；方坯可选等效直径（同面积圆的直径）或直接用边长',
                style: TextStyle(fontSize: 11, color: cs.onSurfaceVariant),
              ),

              const Divider(height: kSpace32),

              // Section: Density
              _sectionHeader('密度调整', cs),
              Padding(
                padding: const EdgeInsets.only(top: kSpace8),
                child: Align(
                  alignment: Alignment.centerLeft,
                  child: SizedBox(
                    width: 120,
                    child: TextField(
                      controller: _densityCtrl,
                      focusNode: _densityFocus,
                      keyboardType: const TextInputType.numberWithOptions(
                        decimal: true,
                      ),
                      style: TextStyle(
                        color: _densityError ? Colors.orange : cs.onSurface,
                      ),
                      decoration: const InputDecoration(
                        isDense: true,
                        suffixText: 'g/cm³',
                        border: OutlineInputBorder(),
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
                ),
              ),

              const Divider(height: kSpace32),

              // Section: Grade Management Entry
              ListTile(
                leading: const Icon(Icons.science_outlined),
                title: const Text('牌号管理'),
                subtitle: const Text('添加、编辑、删除牌号及密度'),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => Navigator.of(context).push(
                  MaterialPageRoute<void>(builder: (_) => const GradePage()),
                ),
              ),

              const Divider(height: kSpace32),

              // About
              ListTile(
                leading: const Icon(Icons.info_outline),
                title: const Text('关于 TiForge'),
                subtitle: const Text('钛合金锻造镦拔计算器'),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => showAboutDialog(
                  context: context,
                  applicationIcon: const FlutterLogo(size: 50),
                  applicationName: 'TiForge',
                  applicationVersion: kAppVersion,
                  applicationLegalese: '© 2026 TiForge',
                  children: [
                    const SizedBox(height: kSpace12),
                    const Text(
                      '钛合金锻造镦拔计算器\n感谢使用',
                      style: TextStyle(height: 1.5),
                    ),
                    const Divider(height: kSpace24),
                    const Row(
                      children: [
                        Icon(Icons.person, size: 18, color: Colors.grey),
                        SizedBox(width: kSpace8),
                        Text(
                          '软件作者：',
                          style: TextStyle(fontWeight: FontWeight.bold),
                        ),
                        Text('jiayu'),
                      ],
                    ),
                    const SizedBox(height: kSpace8),
                    const Row(
                      children: [
                        Icon(Icons.email, size: 18, color: Colors.grey),
                        SizedBox(width: kSpace8),
                        Text(
                          '联系方式：',
                          style: TextStyle(fontWeight: FontWeight.bold),
                        ),
                        Text('vme50@tiforge.kfc'),
                      ],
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

  Widget _sectionHeader(String title, ColorScheme cs) {
    return Padding(
      padding: const EdgeInsets.only(bottom: kSpace8),
      child: Text(
        title,
        style: TextStyle(
          fontSize: 15,
          fontWeight: FontWeight.w700,
          color: cs.primary,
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

    return Padding(
      padding: const EdgeInsets.only(top: kSpace4),
      child: Wrap(
        spacing: kSpace14,
        runSpacing: kSpace14,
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
                          ? Border.all(color: cs.onSurface, width: 2.5)
                          : null,
                    ),
                    child: selected == o.name
                        ? const Icon(Icons.check, size: 18, color: Colors.white)
                        : null,
                  ),
                  const SizedBox(height: kSpace4),
                  Text(
                    o.name,
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: selected == o.name
                          ? FontWeight.w600
                          : FontWeight.w400,
                      color: selected == o.name
                          ? cs.primary
                          : cs.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}
