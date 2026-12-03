import 'package:material_ui/material_ui.dart';
import 'package:food_locker/core/app_updates.dart';
import 'package:food_locker/features/bracelet/data/bracelet_manager.dart';
import 'package:food_locker/ui/pages/bite_analytics_page.dart';
import 'package:food_locker/ui/pages/bite_page.dart';
import 'package:food_locker/ui/pages/bracelet_page.dart';
import 'package:food_locker/ui/pages/home_page.dart';
import 'package:food_locker/ui/pages/settings_page.dart';
import 'package:food_locker/ui/pages/weight_page.dart';
import 'package:provider/provider.dart';

/// The shell's four tabs, in bottom-navigation order. Names the single source
/// of truth for that order so tab-specific behaviour (the Bite analytics
/// action, the Bite wake-lock) keys off `AppTab.bite.index` instead of a bare
/// literal that drifts when the order is reshuffled.
enum AppTab { home, weight, bite, settings }

class AppShell extends StatefulWidget {
  const AppShell({super.key, this.appUpdates});

  /// Defaults to the platform's own; tests pass a fake.
  final AppUpdates? appUpdates;

  @override
  State<AppShell> createState() => _AppShellState();
}

class _AppShellState extends State<AppShell> {
  int _currentIndex = 0;
  late final AppUpdates _appUpdates = widget.appUpdates ?? createAppUpdates();

  @override
  void initState() {
    super.initState();
    _appUpdates.ready.then((_) {
      if (!mounted) return;
      // Left for the user to act on, so a reload never lands mid-meal.
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: const Text('A new version is ready'),
          duration: const Duration(days: 1),
          showCloseIcon: true,
          action: SnackBarAction(
            label: 'Reload',
            onPressed: _appUpdates.reload,
          ),
        ),
      );
    });
  }

  static const List<String> _titles = ['Home', 'Weight', 'Bite', 'Settings'];

  void _onTabTapped(int index) {
    setState(() {
      _currentIndex = index;
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(_titles[_currentIndex]),
        actions: [
          if (_currentIndex == AppTab.bite.index) const _BraceletButton(),
          if (_currentIndex == AppTab.bite.index)
            IconButton(
              icon: const Icon(Icons.bar_chart_rounded),
              tooltip: 'Bite analytics',
              onPressed: () => Navigator.of(context).push(
                MaterialPageRoute(builder: (_) => const BiteAnalyticsPage()),
              ),
            ),
        ],
      ),
      body: IndexedStack(
        index: _currentIndex,
        children: [
          const HomePage(),
          const WeightPage(),
          // The Bite tab keeps the screen awake while logging; tell it whether
          // it is the visible tab so it can release the wake-lock when hidden.
          BitePage(isActive: _currentIndex == AppTab.bite.index),
          const SettingsPage(),
        ],
      ),
      bottomNavigationBar: BottomNavigationBar(
        type: BottomNavigationBarType.fixed,
        currentIndex: _currentIndex,
        onTap: _onTabTapped,
        items: const [
          BottomNavigationBarItem(
            icon: Icon(Icons.home_outlined),
            activeIcon: Icon(Icons.home_rounded),
            label: 'Home',
          ),
          BottomNavigationBarItem(
            icon: Icon(Icons.monitor_weight_outlined),
            activeIcon: Icon(Icons.monitor_weight_rounded),
            label: 'Weight',
          ),
          BottomNavigationBarItem(
            icon: Icon(Icons.restaurant_outlined),
            activeIcon: Icon(Icons.restaurant_rounded),
            label: 'Bite',
          ),
          BottomNavigationBarItem(
            icon: Icon(Icons.settings_outlined),
            activeIcon: Icon(Icons.settings_rounded),
            label: 'Settings',
          ),
        ],
      ),
    );
  }
}

/// Opens the bracelet page; blue while a bracelet is connected. Absent where
/// bracelets are unsupported, so the web build has no route to the page.
class _BraceletButton extends StatelessWidget {
  const _BraceletButton();

  @override
  Widget build(BuildContext context) {
    final (isSupported, isConnected) = context.select(
      (BraceletManager m) => (m.isSupported, m.isConnected),
    );
    if (!isSupported) return const SizedBox.shrink();
    return IconButton(
      icon: Icon(
        isConnected ? Icons.bluetooth_connected : Icons.bluetooth,
        color: isConnected ? Colors.blue : null,
      ),
      tooltip: 'Bracelet',
      onPressed: () => Navigator.of(context).push(
        MaterialPageRoute(builder: (_) => const BraceletPage()),
      ),
    );
  }
}
