import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import '../models/forging_provider.dart';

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
            // Section: Side/Diameter Bounds
            _sectionHeader('边长/直径限制', cs),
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

            // Section: Slider Step
            _sectionHeader('滑动调节步长 (mm)', cs),
            _SegmentedToggle<int>(
              value: p.sliderStep,
              options: const [1, 2, 5],
              labelFormatter: (v) => '$v',
              onChanged: (v) => p.setSliderStep(v),
            ),

            const Divider(height: 32),

            // Section: Display Rounding
            _sectionHeader('取整规则', cs),
            _SegmentedToggle<int>(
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
              child: Row(
                children: [
                  const Text('密度值'),
                  const SizedBox(width: 16),
                  SizedBox(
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
                ],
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
            child: _NumberInputWidget(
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
            child: _NumberInputWidget(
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

// ==========================================
// 提取出来的一个单独负责数字输入的 StatefulWidget
// 用于保持 TextField 自身的 Controller 和 FocusNode 状态
// ==========================================
class _NumberInputWidget extends StatefulWidget {
  final String label;
  final double value;
  final String unit;
  final int decimals;
  final ColorScheme cs;
  final bool Function(double) isValid;
  final ValueChanged<double> onChanged;

  const _NumberInputWidget({
    required this.label,
    required this.value,
    required this.unit,
    required this.decimals,
    required this.cs,
    required this.isValid,
    required this.onChanged,
  });

  @override
  State<_NumberInputWidget> createState() => _NumberInputWidgetState();
}

class _NumberInputWidgetState extends State<_NumberInputWidget> {
  late final TextEditingController _ctrl;
  late final FocusNode _focusNode;
  bool _error = false;

  @override
  void initState() {
    super.initState();
    _ctrl = TextEditingController(
      text: widget.value.toStringAsFixed(widget.decimals),
    );
    _focusNode = FocusNode();
    _focusNode.addListener(_syncTextOnFocusLost);
  }

  void _syncTextOnFocusLost() {
    if (!_focusNode.hasFocus) {
      _error = false;
      _ctrl.text = widget.value.toStringAsFixed(widget.decimals);
    }
  }

  @override
  void didUpdateWidget(covariant _NumberInputWidget oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.value != oldWidget.value && !_focusNode.hasFocus) {
      _error = false;
      _ctrl.text = widget.value.toStringAsFixed(widget.decimals);
    }
  }

  @override
  void dispose() {
    _focusNode.removeListener(_syncTextOnFocusLost);
    _ctrl.dispose();
    _focusNode.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          widget.label,
          style: TextStyle(fontSize: 12, color: widget.cs.onSurfaceVariant),
        ),
        const SizedBox(height: 4),
        TextField(
          controller: _ctrl,
          focusNode: _focusNode,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          style: TextStyle(
            color: _error ? Colors.orange : widget.cs.onSurface,
          ),
          decoration: InputDecoration(
            isDense: true,
            suffixText: widget.unit.isNotEmpty ? widget.unit : null,
            border: const OutlineInputBorder(),
            contentPadding: const EdgeInsets.symmetric(
              horizontal: 10,
              vertical: 10,
            ),
          ),
          onChanged: (v) {
            final d = double.tryParse(v);
            if (d == null || d.isNaN || d.isInfinite) {
              setState(() => _error = v.isNotEmpty);
              return;
            }
            if (!widget.isValid(d)) {
              setState(() => _error = true);
              return;
            }
            setState(() => _error = false);
            widget.onChanged(d);
          },
        ),
      ],
    );
  }
}

class _SegmentedToggle<T> extends StatelessWidget {
  final T value;
  final List<T> options;
  final String Function(T) labelFormatter;
  final ValueChanged<T> onChanged;

  const _SegmentedToggle({
    required this.value,
    required this.options,
    required this.labelFormatter,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final n = options.length;
    final selectedIndex = options.indexOf(value);

    return Container(
      height: 36,
      decoration: BoxDecoration(
        color: cs.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: cs.outlineVariant.withAlpha(128), width: 1.5),
      ),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final segW = constraints.maxWidth / n;

          return Stack(
            alignment: Alignment.center,
            children: [
              AnimatedAlign(
                duration: const Duration(milliseconds: 400),
                curve: Curves.elasticOut,
                alignment: _alignmentForIndex(selectedIndex, n),
                child: Container(
                  width: segW,
                  height: 36,
                  decoration: BoxDecoration(
                    color: cs.primary,
                    borderRadius: BorderRadius.circular(14),
                  ),
                ),
              ),
              Row(
                children: List.generate(n, (i) {
                  final selected = i == selectedIndex;
                  return Expanded(
                    child: GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onTap: () {
                        HapticFeedback.lightImpact();
                        onChanged(options[i]);
                      },
                      child: SizedBox(
                        height: double.infinity,
                        child: Center(
                          child: AnimatedDefaultTextStyle(
                            duration: const Duration(milliseconds: 250),
                            style: TextStyle(
                              fontSize: selected ? 15 : 13,
                              fontWeight: selected
                                  ? FontWeight.w700
                                  : FontWeight.w400,
                              color: selected
                                  ? cs.onPrimary
                                  : cs.onSurfaceVariant,
                            ),
                            child: Text(labelFormatter(options[i])),
                          ),
                        ),
                      ),
                    ),
                  );
                }),
              ),
            ],
          );
        },
      ),
    );
  }

  Alignment _alignmentForIndex(int index, int total) {
    if (total <= 1) return Alignment.center;
    final x = -1.0 + (2.0 * index / (total - 1));
    return Alignment(x, 0);
  }
}
