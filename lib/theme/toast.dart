import 'dart:async';

import 'package:flutter/material.dart';

import 'morci_theme.dart';
import 'motion.dart';

/// Aviso breve y acogedor: aparece con un fundido y se quita solo.
///
/// Se usa en lugar de `SnackBar` porque el timer de auto-cierre de
/// `ScaffoldMessenger` se crea dentro del `build` que corre tras la
/// animación de apertura, así que el aviso puede quedar en pantalla mucho
/// más que el `duration` pedido. Aquí el cierre depende sólo de [lifetime].
void showMorciToast(
  BuildContext context,
  String message, {
  Duration lifetime = const Duration(milliseconds: 1800),
}) {
  OverlayEntry? entry;
  var mounted = true;
  entry = OverlayEntry(
    builder: (context) => _ToastBubble(
      message: message,
      lifetime: lifetime,
      onDone: () {
        if (!mounted) return;
        mounted = false;
        entry!.remove();
      },
    ),
  );
  Overlay.of(context).insert(entry);
}

class _ToastBubble extends StatefulWidget {
  const _ToastBubble({
    required this.message,
    required this.lifetime,
    required this.onDone,
  });

  final String message;
  final Duration lifetime;
  final VoidCallback onDone;

  @override
  State<_ToastBubble> createState() => _ToastBubbleState();
}

class _ToastBubbleState extends State<_ToastBubble>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: MorciMotion.reduceMotion ? Duration.zero : MorciMotion.medium,
    );
    _controller.forward();
    _timer = Timer(widget.lifetime, widget.onDone);
  }

  @override
  void dispose() {
    _timer?.cancel();
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Align(
      alignment: const Alignment(0, 0.92),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 24),
        child: FadeTransition(
          opacity: CurvedAnimation(parent: _controller, curve: MorciMotion.curve),
          child: Material(
            color: theme.colorScheme.surfaceContainerHigh,
            borderRadius: BorderRadius.circular(MorciTheme.radius),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
              child: Text(
                widget.message,
                textAlign: TextAlign.center,
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: theme.colorScheme.onSurface,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
