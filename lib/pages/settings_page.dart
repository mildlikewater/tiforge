import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import '../app_info.dart';
import '../models/forging_provider.dart';
import '../theme/app_constants.dart';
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
          child: ListView(
            padding: const EdgeInsets.symmetric(horizontal: kSpace16, vertical: kSpace8),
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

              // Section: Slider Step
              _sectionHeader('滑动调节步长 (mm)', cs),
              SegmentedToggle<int>(
                value: p.sliderStep,
                options: const [1, 2, 5, 10],
                labelFormatter: (v) => '$v',
                onChanged: (v) => p.setSliderStep(v),
              ),

              const Divider(height: kSpace32),

              // Section: Display Rounding
              _sectionHeader('取整规则', cs),
              SegmentedToggle<int>(
                value: p.displayRounding,
                options: const [1, 5, 10],
                labelFormatter: (v) => '$v',
                onChanged: (v) => p.setDisplayRounding(v),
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
                HapticFeedback.lightImpact();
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
