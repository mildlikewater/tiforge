import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'models/forging_provider.dart';
import 'models/solver_controller.dart';
import 'pages/calculator_page.dart';
import 'pages/settings_page.dart';
import 'pages/solver_page.dart';
import 'theme/app_experience.dart';
import 'theme/app_theme.dart';
import 'theme/design_tokens.dart';
import 'widgets/floating_nav_bar.dart';
import 'widgets/scheme_panel.dart';

void main() {
  runApp(const TiForgeApp());
}

class TiForgeApp extends StatelessWidget {
  const TiForgeApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MultiProvider(
      providers: [
        ChangeNotifierProvider(create: (_) => ForgingProvider()..loadSettings()),
        ChangeNotifierProvider(create: (_) => SolverController()),
      ],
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

    return AppExperienceScope(
      experience: AppExperience(
        motionEnabled: p.animationsEnabled,
        hapticsEnabled: p.hapticsEnabled,
      ),
      child: MaterialApp(
        title: 'TiForge',
        debugShowCheckedModeBanner: false,
        // 当前只提供浅色版；深色主题待视觉适配后再开放。
        theme: buildAppTheme(seed),
        themeMode: ThemeMode.light,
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
        // 内容延伸到底部，滚动时从悬浮胶囊两侧与下方穿过。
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
                            color: AppPalette.ink.withValues(alpha: 0.28),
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
                        child: Container(
                          width: 300,
                          height: double.infinity,
                          decoration: const BoxDecoration(
                            color: AppPalette.page,
                            boxShadow: [
                              BoxShadow(
                                color: Color(0x33101A21),
                                blurRadius: 24,
                                offset: Offset(6, 0),
                              ),
                            ],
                          ),
                          child: SchemePanel(onClose: _closeSchemes),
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
