import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import '../models/forging_provider.dart';
import '../widgets/matrix_panel.dart';
import '../widgets/sequence_panel.dart';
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
          PopupMenuButton<String>(
            tooltip: '选择牌号',
            onSelected: (name) {
              for (final g in p.alloyGrades) {
                if (g.name == name) {
                  p.setAlloyGrade(g);
                  break;
                }
              }
            },
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    p.alloyGradeName,
                    style: TextStyle(
                      fontSize:
                          Theme.of(context).textTheme.titleLarge?.fontSize ?? 22,
                      fontWeight: FontWeight.w600,
                      color: Theme.of(context).colorScheme.onSurface,
                    ),
                  ),
                  const Icon(Icons.arrow_drop_down),
                ],
              ),
            ),
            itemBuilder: (context) {
              final cs = Theme.of(context).colorScheme;
              return [
                for (final g in p.alloyGrades)
                  PopupMenuItem(
                    value: g.name,
                    child: Row(
                      children: [
                        Icon(
                          g.name == p.alloyGradeName
                              ? Icons.check_circle
                              : Icons.radio_button_unchecked,
                          size: 16,
                          color: g.name == p.alloyGradeName
                              ? cs.primary
                              : cs.outlineVariant,
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            g.name,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(fontSize: 14),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Text(
                          g.density.toStringAsFixed(2),
                          style: TextStyle(
                            fontSize: 12,
                            color: cs.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ),
                  ),
              ];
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

            // Unified sequence panel
            const SequencePanel(),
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
        ProcessMode.single => '单次镦拔',
        ProcessMode.doublePass => '两墩两拔',
        ProcessMode.triplePass => '三墩三拔',
      },
      onChanged: (m) => p.setProcessMode(m),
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
