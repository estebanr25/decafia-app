import 'package:flutter/material.dart';

import '../copy/strings.dart';
import '../theme/tokens.dart';
import 'analyze_screen.dart';
import 'guide_screen.dart';
import 'history_screen.dart';
import 'home_screen.dart';
import 'map_screen.dart';

/// Four destinations and one main action ("Analizar hoja"), reachable with
/// the thumb from every tab.
class AppShell extends StatefulWidget {
  const AppShell({super.key});

  @override
  State<AppShell> createState() => _AppShellState();
}

class _AppShellState extends State<AppShell> {
  int _index = 0;

  void _select(int i) => setState(() => _index = i);

  @override
  Widget build(BuildContext context) {
    final tabs = <Widget>[
      HomeScreen(onSelectTab: _select),
      const HistoryScreen(),
      const MapScreen(),
      const GuideScreen(),
    ];
    return PopScope(
      // Back from another tab returns to Inicio before leaving the app.
      canPop: _index == 0,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _select(0);
      },
      child: Scaffold(
        body: IndexedStack(index: _index, children: tabs),
        floatingActionButtonLocation: FloatingActionButtonLocation.centerFloat,
        floatingActionButton: FloatingActionButton.extended(
          heroTag: 'analyze',
          onPressed: () => startAnalysis(context),
          icon: const Icon(Icons.center_focus_strong_outlined),
          label: const Text(S.ctaAnalyze),
        ),
        bottomNavigationBar: DecoratedBox(
          decoration: const BoxDecoration(border: Border(top: BorderSide(color: Tokens.rule))),
          child: NavigationBar(
            selectedIndex: _index,
            onDestinationSelected: _select,
            destinations: const [
              NavigationDestination(icon: Icon(Icons.home_outlined), selectedIcon: Icon(Icons.home), label: S.navHome),
              NavigationDestination(
                icon: Icon(Icons.photo_library_outlined),
                selectedIcon: Icon(Icons.photo_library),
                label: S.navHistory,
              ),
              NavigationDestination(icon: Icon(Icons.map_outlined), selectedIcon: Icon(Icons.map), label: S.navMap),
              NavigationDestination(
                icon: Icon(Icons.menu_book_outlined),
                selectedIcon: Icon(Icons.menu_book),
                label: S.navGuide,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
