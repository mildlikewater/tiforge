import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import '../models/forging_provider.dart';
import '../widgets/matrix_panel.dart';
import '../widgets/forging_card.dart';
import '../widgets/multi_pass_panel.dart';
import '../widgets/settings_widgets.dart';

class CalculatorPage extends StatelessWidget {
  const CalculatorPage({super.key});

  @override
  Widget build(BuildContext context) {
    final p = context.watch<ForgingProvider>();

    return Scaffold(
      appBar: AppBar(
        title: const Text('TiForge'),
        actions: [
          IconButton(
            icon: const Icon(Icons.description_outlined),
            onPressed: () {
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(content: Text('该页面施工中...')),
              );
            },
          ),
        ],
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // 2x2 Matrix Panel
            const MatrixPanel(),
            const SizedBox(height: 20),

            // Process mode: 1-1 / 2-2 / 3-3
            _ProcessModeSelector(),
            const SizedBox(height: 20),

            // Process Order Toggle
            _ProcessOrderToggle(
              upsetFirst: p.upsetFirst,
              onChanged: (v) => p.setUpsetFirst(v),
            ),
            const SizedBox(height: 20),

            // Slider adjustment settings
            _SliderSettingsPanel(),
            const SizedBox(height: 20),

            if (p.isMultiMode)
              const MultiPassPanel()
            else ...[
              // Card 1
              const ForgingCard(cardIndex: 1),
              // Card 2
              const ForgingCard(cardIndex: 2),
            ],
          ],
        ),
      ),
    );
  }
}

class _ProcessModeSelector extends StatelessWidget {
  const _ProcessModeSelector();

  @override
  Widget build(BuildContext context) {
    final p = context.watch<ForgingProvider>();

    return SegmentedToggle<ProcessMode>(
      value: p.processMode,
      options: const [
        ProcessMode.single,
        ProcessMode.doublePass,
        ProcessMode.triplePass,
      ],
      labelFormatter: (m) => switch (m) {
        ProcessMode.single => '一对一',
        ProcessMode.doublePass => '两墩两拔',
        ProcessMode.triplePass => '三墩三拔',
      },
      onChanged: (m) => p.setProcessMode(m),
    );
  }
}

class _SliderSettingsPanel extends StatelessWidget {
  const _SliderSettingsPanel();

  @override
  Widget build(BuildContext context) {
    final p = context.watch<ForgingProvider>();
    final cs = Theme.of(context).colorScheme;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: Text(
            '滑块调节',
            style: TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w700,
              color: cs.primary,
            ),
          ),
        ),
        Row(
          children: [
            Text(
              '步长',
              style: TextStyle(fontSize: 13, color: cs.onSurfaceVariant),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: SegmentedToggle<int>(
                value: p.sliderStep,
                options: const [1, 2, 5],
                labelFormatter: (v) => '$v mm',
                onChanged: (v) => p.setSliderStep(v),
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            Expanded(
              child: NumberInputWidget(
                label: '最小边长/直径',
                value: p.minSideOrDiameter,
                unit: 'mm',
                decimals: 0,
                cs: cs,
                isValid: (v) => v > 0 && v < p.maxSideOrDiameter,
                onChanged: (v) => p.setMinSideOrDiameter(v),
              ),
            ),
            const SizedBox(width: 16),
            Expanded(
              child: NumberInputWidget(
                label: '最大边长/直径',
                value: p.maxSideOrDiameter,
                unit: 'mm',
                decimals: 0,
                cs: cs,
                isValid: (v) => v > p.minSideOrDiameter,
                onChanged: (v) => p.setMaxSideOrDiameter(v),
              ),
            ),
          ],
        ),
      ],
    );
  }
}

class _ProcessOrderToggle extends StatelessWidget {
  final bool upsetFirst;
  final ValueChanged<bool> onChanged;

  const _ProcessOrderToggle({
    required this.upsetFirst,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;

    return Container(
      height: 44,
      decoration: BoxDecoration(
        color: cs.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: cs.outlineVariant.withAlpha(128), width: 1.5),
      ),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final halfW = constraints.maxWidth / 2;

          return Stack(
            alignment: Alignment.center,
            children: [
              AnimatedAlign(
                duration: const Duration(milliseconds: 400),
                curve: Curves.elasticOut,
                alignment: upsetFirst ? Alignment.centerLeft : Alignment.centerRight,
                child: Container(
                  width: halfW,
                  height: 44,
                  decoration: BoxDecoration(
                    color: cs.primary,
                    borderRadius: BorderRadius.circular(14),
                  ),
                ),
              ),
              Row(
                children: [
                  Expanded(
                    child: GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onTap: () {
                        HapticFeedback.lightImpact();
                        onChanged(true);
                      },
                      child: _buildOption('先镦', upsetFirst, cs),
                    ),
                  ),
                  Expanded(
                    child: GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onTap: () {
                        HapticFeedback.lightImpact();
                        onChanged(false);
                      },
                      child: _buildOption('先拔', !upsetFirst, cs),
                    ),
                  ),
                ],
              ),
            ],
          );
        },
      ),
    );
  }

  Widget _buildOption(String text, bool selected, ColorScheme cs) {
    return SizedBox(
      height: double.infinity,
      child: Center(
        child: AnimatedDefaultTextStyle(
          duration: const Duration(milliseconds: 250),
          style: TextStyle(
            fontSize: selected ? 16 : 14,
            fontWeight: selected ? FontWeight.w700 : FontWeight.w400,
            color: selected ? cs.onPrimary : cs.onSurfaceVariant,
          ),
          child: Text(text),
        ),
      ),
    );
  }
}
