import 'package:flutter/material.dart';

import '../../theme/motion.dart';
import '../entries/entry_screen.dart';
import '../settings/settings_screen.dart';

/// Navegación del spec: Hoy, Calendario, Stats, Ajustes.
/// Hoy ya registra; Calendario y Stats se llenan en las fases 2-4 y por
/// ahora muestran el hueco reservado, en español.
class MorciShell extends StatefulWidget {
  const MorciShell({super.key});

  @override
  State<MorciShell> createState() => _MorciShellState();
}

class _MorciShellState extends State<MorciShell> {
  int _index = 0;

  static const List<Widget> _pages = <Widget>[
    EntryScreen(),
    _PlaceholderPage(
      emoji: '🗓️',
      body: 'Vista mensual con las celdas coloreadas por el mood medio del día, '
          'filtros por tracker y el año en píxeles.',
    ),
    _PlaceholderPage(
      emoji: '📊',
      body: 'Tendencia del mood, rachas por tracker y "qué acompaña a un buen día".',
    ),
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
          NavigationDestination(icon: Icon(Icons.wb_sunny_outlined), label: 'Hoy'),
          NavigationDestination(icon: Icon(Icons.calendar_month_outlined), label: 'Calendario'),
          NavigationDestination(icon: Icon(Icons.insights_outlined), label: 'Stats'),
          NavigationDestination(icon: Icon(Icons.settings_outlined), label: 'Ajustes'),
        ],
      ),
    );
  }
}

class _PlaceholderPage extends StatelessWidget {
  const _PlaceholderPage({
    required this.emoji,
    required this.body,
  });

  final String emoji;
  final String body;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Text(emoji, style: TextStyle(fontSize: 48)),
            const SizedBox(height: 16),
            Text(
              body,
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.bodyLarge,
            ),
          ],
        ),
      ),
    );
  }
}
