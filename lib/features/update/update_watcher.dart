import 'package:flutter/material.dart';

import 'update_controller.dart';
import 'update_dialog.dart';

/// Comprueba la release cada vez que se abre la app (sin límite) y al volver
/// de `resumed` (como mucho una vez cada 6 horas). Los fallos de red son
/// silenciosos.
class UpdateWatcher extends StatefulWidget {
  const UpdateWatcher({
    super.key,
    required this.controller,
    required this.child,
  });

  final UpdateController controller;
  final Widget child;

  @override
  State<UpdateWatcher> createState() => _UpdateWatcherState();
}

class _UpdateWatcherState extends State<UpdateWatcher> {
  late final AppLifecycleListener _lifecycle;

  @override
  void initState() {
    super.initState();
    _lifecycle = AppLifecycleListener(onResume: _check);
    WidgetsBinding.instance.addPostFrameCallback((_) => _check(force: true));
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    super.dispose();
  }

  Future<void> _check({bool force = false}) async {
    final result = await widget.controller.check(force: force);
    if (!mounted || !result.isNewRelease) return;
    await showUpdateDialog(context, result.release!);
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
