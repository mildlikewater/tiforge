import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'models/forging_provider.dart';
import 'pages/calculator_page.dart';
import 'pages/settings_page.dart';
import 'widgets/floating_nav_bar.dart';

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

    return MaterialApp(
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

  @override
  Widget build(BuildContext context) {
    final goingRight = _currentIndex > _previousIndex;

    return Scaffold(
      // 内容延伸到底部，滚动时从悬浮胶囊下方穿过（毛玻璃效果）
      extendBody: true,
      body: AnimatedSwitcher(
        duration: const Duration(milliseconds: 400),
        switchInCurve: Curves.easeOutCubic,
        switchOutCurve: Curves.easeInCubic,
        transitionBuilder: (child, animation) {
          final begin = Offset(goingRight ? 0.2 : -0.2, 0);
          final slideAnim = Tween<Offset>(begin: begin, end: Offset.zero)
              .animate(
                CurvedAnimation(parent: animation, curve: Curves.easeOutCubic),
              );
          return SlideTransition(
            position: slideAnim,
            child: FadeTransition(opacity: animation, child: child),
          );
        },
        child: _currentIndex == 0
            ? const CalculatorPage(key: ValueKey(0))
            : const SettingsPage(key: ValueKey(1)),
      ),
      bottomNavigationBar: FloatingNavBar(
        items: const [
          FloatingNavItem(icon: Icons.calculate_outlined, label: '计算'),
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
    );
  }
}
