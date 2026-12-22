import 'package:material_ui/material_ui.dart';
import '../services/app_state.dart';
import 'calendar_screen.dart';
import 'dashboard_screen.dart';
import 'more_screen.dart';
import 'notifications_screen.dart';

class HomeShell extends StatefulWidget {
  const HomeShell({super.key, required this.appState});

  final AppState appState;

  @override
  State<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends State<HomeShell> {
  int _tabIndex = 0;
  DateTime? _focusedCalendarDate;

  void _jumpToDate(DateTime date) {
    setState(() {
      _focusedCalendarDate = date;
      _tabIndex = 1;
    });
  }

  @override
  Widget build(BuildContext context) {
    final screens = [
      DashboardScreen(
        appState: widget.appState,
        onJumpToDate: _jumpToDate,
        onOpenNotifications: () => setState(() => _tabIndex = 2),
      ),
      CalendarScreen(
        appState: widget.appState,
        focusedDate: _focusedCalendarDate,
      ),
      NotificationsScreen(appState: widget.appState),
      MoreScreen(appState: widget.appState),
    ];

    return Scaffold(
      body: IndexedStack(index: _tabIndex, children: screens),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _tabIndex,
        onDestinationSelected: (idx) => setState(() => _tabIndex = idx),
        destinations: const [
          NavigationDestination(
            icon: Icon(Icons.home_outlined),
            selectedIcon: Icon(Icons.home_rounded),
            label: 'Start',
          ),
          NavigationDestination(
            icon: Icon(Icons.calendar_month_outlined),
            selectedIcon: Icon(Icons.calendar_month_rounded),
            label: 'Kalendarz',
          ),
          NavigationDestination(
            icon: Icon(Icons.notifications_none_rounded),
            selectedIcon: Icon(Icons.notifications_active_rounded),
            label: 'Alerty',
          ),
          NavigationDestination(
            icon: Icon(Icons.widgets_outlined),
            selectedIcon: Icon(Icons.widgets_rounded),
            label: 'Więcej',
          ),
        ],
      ),
    );
  }
}
