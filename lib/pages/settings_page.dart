import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../models/forging_provider.dart';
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
    _syncDensity(_provider);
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
    _syncDensity(_provider);
  }

  void _syncAfterFocusChange() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _syncDensity(_provider);
    });
  }

  void _syncDensity(ForgingProvider p) {
    if (!_densityFocus.hasFocus) {
      _densityError = false;
      _densityCtrl.text = p.density.toString();
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = context.watch<ForgingProvider>();
    final cs = Theme.of(context).colorScheme;

    if (!p.settingsLoaded) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }

    return Scaffold(
      appBar: AppBar(toolbarHeight: 0, backgroundColor: cs.surface),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
          children: [
            // Section: Slider Step
            _sectionHeader('滑动调节步长 (mm)', cs),
            SegmentedToggle<int>(
              value: p.sliderStep,
              options: const [1, 2, 5, 10],
              labelFormatter: (v) => '$v',
              onChanged: (v) => p.setSliderStep(v),
            ),

            const Divider(height: 32),

            // Section: Side/Diameter Bounds
            _sectionHeader('边长/直径限制', cs),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('自动计算范围'),
              subtitle: const Text('根据毛坯尺寸自动推算，可手动覆盖'),
              value: p.autoBounds,
              onChanged: (v) => p.setAutoBounds(v),
            ),
            _buildRangeSetting(
              context,
              lowLabel: '最小值',
              highLabel: '最大值',
              lowValue: p.minSideOrDiameter,
              highValue: p.maxSideOrDiameter,
              unit: 'mm',
              decimals: 0,
              lowValidator: (v) => v > 0 && v < p.maxSideOrDiameter,
              highValidator: (v) => v > p.minSideOrDiameter,
              onLowChanged: (v) => p.setMinSideOrDiameter(v),
              onHighChanged: (v) => p.setMaxSideOrDiameter(v),
            ),

            const Divider(height: 32),

            // Section: Display Rounding
            _sectionHeader('取整规则', cs),
            SegmentedToggle<int>(
              value: p.displayRounding,
              options: const [1, 5, 10],
              labelFormatter: (v) => '$v',
              onChanged: (v) => p.setDisplayRounding(v),
            ),

            const Divider(height: 32),

            // Section: K Warning Thresholds
            _sectionHeader('K 值警告阈值', cs),
            _buildRangeSetting(
              context,
              lowLabel: '下限',
              highLabel: '上限',
              lowValue: p.kWarningLow,
              highValue: p.kWarningHigh,
              unit: '',
              decimals: 2,
              lowValidator: (v) => v > 0 && v < p.kWarningHigh,
              highValidator: (v) => v > p.kWarningLow,
              onLowChanged: (v) => p.setKWarningLow(v),
              onHighChanged: (v) => p.setKWarningHigh(v),
            ),

            const Divider(height: 32),

            // Section: Density
            _sectionHeader('密度调整', cs),
            Padding(
              padding: const EdgeInsets.only(top: 8),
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

            const Divider(height: 32),

            // Section: Grade Management Entry
            ListTile(
              leading: const Icon(Icons.science_outlined),
              title: const Text('牌号管理'),
              subtitle: const Text('添加、编辑、删除牌号及密度'),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) => const GradePage(),
                ),
              ),
            ),

            const Divider(height: 32),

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
                applicationVersion: '1.0.0',
                applicationLegalese: '© 2026 TiForge',
                children: [
                  const SizedBox(height: 12),
                  const Text('钛合金锻造镦拔计算器\n感谢使用', style: TextStyle(height: 1.5)),
                  const Divider(height: 24),
                  const Row(
                    children: [
                      Icon(Icons.person, size: 18, color: Colors.grey),
                      SizedBox(width: 8),
                      Text(
                        '软件作者：',
                        style: TextStyle(fontWeight: FontWeight.bold),
                      ),
                      Text('jiayu'),
                    ],
                  ),
                  const SizedBox(height: 8),
                  const Row(
                    children: [
                      Icon(Icons.email, size: 18, color: Colors.grey),
                      SizedBox(width: 8),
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
    );
  }

  Widget _sectionHeader(String title, ColorScheme cs) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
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

  Widget _buildRangeSetting(
    BuildContext context, {
    required String lowLabel,
    required String highLabel,
    required double lowValue,
    required double highValue,
    required String unit,
    required int decimals,
    required bool Function(double) lowValidator,
    required bool Function(double) highValidator,
    required ValueChanged<double> onLowChanged,
    required ValueChanged<double> onHighChanged,
  }) {
    final cs = Theme.of(context).colorScheme;

    return Padding(
      padding: const EdgeInsets.only(top: 8),
      child: Row(
        children: [
          Expanded(
            child: NumberInputWidget(
              label: lowLabel,
              value: lowValue,
              unit: unit,
              decimals: decimals,
              cs: cs,
              isValid: lowValidator,
              onChanged: onLowChanged,
            ),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: NumberInputWidget(
              label: highLabel,
              value: highValue,
              unit: unit,
              decimals: decimals,
              cs: cs,
              isValid: highValidator,
              onChanged: onHighChanged,
            ),
          ),
        ],
      ),
    );
  }
}
