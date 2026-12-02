import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../theme/motion.dart';
import '../calendar/calendar_screen.dart';
import '../entries/entry_screen.dart';
import '../reminders/reminders_controller.dart';
import '../settings/settings_screen.dart';
import '../stats/stats_screen.dart';

/// Navegación del spec: Hoy, Calendario, Stats, Ajustes.
/// Hoy registra, Calendario muestra el historial y Stats lo resume.
class MorciShell extends StatefulWidget {
  const MorciShell({super.key});

  @override
  State<MorciShell> createState() => _MorciShellState();
}

class _MorciShellState extends State<MorciShell> {
  int _index = 0;
  late final ValueNotifier<int> _taps;

  @override
  void initState() {
    super.initState();
    // Tocar un recordatorio lleva a Hoy.
    _taps = context.read<RemindersController>().taps..addListener(_toToday);
  }

  void _toToday() => setState(() => _index = 0);

  @override
  void dispose() {
    _taps.removeListener(_toToday);
    super.dispose();
  }

  static const List<Widget> _pages = <Widget>[
    EntryScreen(),
    CalendarScreen(),
    StatsScreen(),
    SettingsScreen(),
  ];

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      // SafeArea: la barra de estado de Android no tapa la cabecera.
      body: SafeArea(bottom: false, child: MorciMotion.swap(_index, _pages)),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _index,
        onDestinationSelected: (i) => setState(() => _index = i),
        destinations: const [
          NavigationDestination(
            icon: Icon(Icons.wb_sunny_outlined),
            label: 'Hoy',
          ),
          NavigationDestination(
            icon: Icon(Icons.calendar_month_outlined),
            label: 'Calendario',
          ),
          NavigationDestination(
            icon: Icon(Icons.insights_outlined),
            label: 'Stats',
          ),
          NavigationDestination(
            icon: Icon(Icons.settings_outlined),
            label: 'Ajustes',
          ),
        ],
      ),
    );
  }
}
