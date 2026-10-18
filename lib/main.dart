import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'models/forging_provider.dart';
import 'pages/calculator_page.dart';
import 'pages/settings_page.dart';
import 'pages/solver_page.dart';
import 'theme/app_experience.dart';
import 'widgets/floating_nav_bar.dart';
import 'widgets/scheme_panel.dart';

void main() {
  runApp(const TiForgeApp());
}

class TiForgeApp extends StatelessWidget {
  const TiForgeApp({super.key});

  @override
  Widget build(BuildContext context) {
    return ChangeNotifierProvider(
      create: (_) => ForgingProvider()..loadSettings(),
      child: const _AppView(),
    );
  }
}

class _AppView extends StatelessWidget {
  const _AppView();

  @override
  Widget build(BuildContext context) {
    final p = context.watch<ForgingProvider>();
    final seed = p.themeColorOption.seed;
    ThemeData themeFor(Brightness brightness) => ThemeData(
      colorSchemeSeed: seed,
      useMaterial3: true,
      brightness: brightness,
    );

    return AppExperienceScope(
      experience: AppExperience(
        motionEnabled: p.animationsEnabled,
        hapticsEnabled: p.hapticsEnabled,
      ),
      child: MaterialApp(
        title: 'TiForge',
        debugShowCheckedModeBanner: false,
        theme: themeFor(Brightness.light),
        darkTheme: themeFor(Brightness.dark),
        themeMode: switch (p.themeModeSetting) {
          ThemeModeSetting.light => ThemeMode.light,
          ThemeModeSetting.dark => ThemeMode.dark,
          ThemeModeSetting.system => ThemeMode.system,
        },
        home: const AppShell(),
      ),
    );
  }
}

class AppShell extends StatefulWidget {
  const AppShell({super.key});

  @override
  State<AppShell> createState() => _AppShellState();
}

class _AppShellState extends State<AppShell> {
  int _currentIndex = 0;
  int _previousIndex = 0;
  bool _schemesOpen = false;

  void _openSchemes() => setState(() => _schemesOpen = true);

  void _closeSchemes() => setState(() => _schemesOpen = false);

  @override
  Widget build(BuildContext context) {
    final goingRight = _currentIndex > _previousIndex;
    final cs = Theme.of(context).colorScheme;
    final experience = AppExperience.of(context);
    final panelDuration = experience.motion(
      context,
      const Duration(milliseconds: 250),
    );
    final pageDuration = experience.motion(
      context,
      const Duration(milliseconds: 400),
    );

    return PopScope(
      // 侧边栏打开时拦截系统返回键，优先收起侧边栏
      canPop: !_schemesOpen,
      onPopInvokedWithResult: (didPop, result) {
        if (!didPop && _schemesOpen) _closeSchemes();
      },
      child: Scaffold(
        // 内容延伸到底部，滚动时从悬浮胶囊下方穿过（毛玻璃效果）
        extendBody: true,
        body: Stack(
          children: [
            AnimatedSwitcher(
              duration: pageDuration,
              switchInCurve: Curves.easeOutCubic,
              switchOutCurve: Curves.easeInCubic,
              transitionBuilder: (child, animation) {
                final begin = Offset(goingRight ? 0.2 : -0.2, 0);
                final slideAnim = Tween<Offset>(
                  begin: begin,
                  end: Offset.zero,
                ).animate(
                  CurvedAnimation(
                    parent: animation,
                    curve: Curves.easeOutCubic,
                  ),
                );
                return SlideTransition(
                  position: slideAnim,
                  child: FadeTransition(opacity: animation, child: child),
                );
              },
              child: switch (_currentIndex) {
                0 => CalculatorPage(
                  key: const ValueKey(0),
                  onOpenSchemes: _openSchemes,
                ),
                1 => const SolverPage(key: ValueKey(1)),
                _ => const SettingsPage(key: ValueKey(2)),
              },
            ),
            // 方案侧边栏覆盖层：遮罩 + 左侧滑入面板（覆盖整屏，含底部导航区域）
            Offstage(
              offstage: !_schemesOpen,
              child: IgnorePointer(
                ignoring: !_schemesOpen,
                child: Stack(
                  children: [
                    Positioned.fill(
                      child: GestureDetector(
                        behavior: HitTestBehavior.opaque,
                        onTap: _closeSchemes,
                        child: AnimatedOpacity(
                          opacity: _schemesOpen ? 1 : 0,
                          duration: panelDuration,
                          child: ColoredBox(
                            color: Colors.black.withValues(alpha: 0.35),
                          ),
                        ),
                      ),
                    ),
                    Align(
                      alignment: Alignment.centerLeft,
                      child: AnimatedSlide(
                        offset: _schemesOpen
                            ? Offset.zero
                            : const Offset(-1, 0),
                        duration: panelDuration,
                        curve: Curves.easeOutCubic,
                        child: Material(
                          elevation: 20,
                          color: cs.surface,
                          child: SizedBox(
                            width: 300,
                            height: double.infinity,
                            child: SchemePanel(onClose: _closeSchemes),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
        bottomNavigationBar: IgnorePointer(
          // 侧边栏打开时胶囊不可点（同时淡出）
          ignoring: _schemesOpen,
          child: AnimatedOpacity(
            opacity: _schemesOpen ? 0 : 1,
            duration: panelDuration,
            curve: Curves.easeInOut,
            child: FloatingNavBar(
              items: const [
                FloatingNavItem(icon: Icons.calculate_outlined, label: '计算'),
                FloatingNavItem(icon: Icons.swap_horiz, label: '反算'),
                FloatingNavItem(icon: Icons.settings_outlined, label: '设置'),
              ],
              selectedIndex: _currentIndex,
              onSelected: (i) {
                FocusManager.instance.primaryFocus?.unfocus();
                setState(() {
                  _previousIndex = _currentIndex;
                  _currentIndex = i;
                });
              },
            ),
          ),
        ),
      ),
    );
  }
}
