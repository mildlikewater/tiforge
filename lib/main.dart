import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'models/forging_provider.dart';
import 'pages/calculator_page.dart';
import 'pages/settings_page.dart';
import 'pages/grade_page.dart';

void main() {
  runApp(const TiForgeApp());
}

class TiForgeApp extends StatelessWidget {
  const TiForgeApp({super.key});

  @override
  Widget build(BuildContext context) {
    return ChangeNotifierProvider(
      create: (_) => ForgingProvider()..loadSettings(),
      child: MaterialApp(
        title: 'TiForge',
        debugShowCheckedModeBanner: false,
        theme: ThemeData(
          colorSchemeSeed: Colors.blue[800],
          useMaterial3: true,
          brightness: Brightness.light,
        ),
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

  @override
  Widget build(BuildContext context) {
    final goingRight = _currentIndex > _previousIndex;

    return Scaffold(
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
        child: switch (_currentIndex) {
          0 => const CalculatorPage(key: ValueKey(0)),
          1 => const SettingsPage(key: ValueKey(1)),
          _ => const GradePage(key: ValueKey(2)),
        },
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _currentIndex,
        onDestinationSelected: (i) {
          HapticFeedback.selectionClick();
          setState(() {
            _previousIndex = _currentIndex;
            _currentIndex = i;
          });
        },
        destinations: const [
          NavigationDestination(
            icon: Icon(Icons.calculate_outlined),
            selectedIcon: Icon(Icons.calculate),
            label: '计算',
          ),
          NavigationDestination(
            icon: Icon(Icons.settings_outlined),
            selectedIcon: Icon(Icons.settings),
            label: '设置',
          ),
          NavigationDestination(
            icon: Icon(Icons.science_outlined),
            selectedIcon: Icon(Icons.science),
            label: '牌号',
          ),
        ],
      ),
    );
  }
}
