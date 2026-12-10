import 'package:material_ui/material_ui.dart';

import '../../../app/app_intents.dart';
import '../application/garage_controller.dart';
import 'history_tab.dart';
import 'home_tab.dart';
import 'service_sheets.dart';
import 'settings_tab.dart';

/// Bottom navigation: home, history, settings.
class HomeShell extends StatefulWidget {
  const HomeShell({super.key, required this.controller, required this.intents});

  final GarageController controller;
  final AppIntents intents;

  @override
  State<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends State<HomeShell> {
  int _tab = 0;

  @override
  void initState() {
    super.initState();
    widget.intents.addListener(_onIntent);
    // The app may have been opened by tapping a notification.
    WidgetsBinding.instance.addPostFrameCallback((_) => _onIntent());
  }

  @override
  void dispose() {
    widget.intents.removeListener(_onIntent);
    super.dispose();
  }

  void _onIntent() {
    if (!mounted || !widget.intents.takeReadingRequest()) return;
    final vehicle = widget.controller.activeVehicle;
    if (vehicle == null) return;
    setState(() => _tab = 0);
    showReadingSheet(
      context,
      controller: widget.controller,
      vehicle: vehicle,
    );
  }

  @override
  Widget build(BuildContext context) {
    final controller = widget.controller;
    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: IndexedStack(
          index: _tab,
          children: [
            HomeTab(controller: controller),
            HistoryTab(controller: controller),
            SettingsTab(controller: controller),
          ],
        ),
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _tab,
        onDestinationSelected: (i) => setState(() => _tab = i),
        destinations: const [
          NavigationDestination(
            icon: Icon(Icons.home_outlined),
            selectedIcon: Icon(Icons.home),
            label: 'خانه',
          ),
          NavigationDestination(
            icon: Icon(Icons.history),
            selectedIcon: Icon(Icons.history),
            label: 'سوابق',
          ),
          NavigationDestination(
            icon: Icon(Icons.settings_outlined),
            selectedIcon: Icon(Icons.settings),
            label: 'تنظیمات',
          ),
        ],
      ),
    );
  }
}
