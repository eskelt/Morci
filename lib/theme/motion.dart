import 'package:flutter/widgets.dart';

/// Duraciones y curva del spec: animaciones suaves de 200-400 ms.
/// La app respeta "reducir movimiento": si el sistema lo pide, no se
/// animan las transiciones ([reduceMotion] y [fade]).
class MorciMotion {
  MorciMotion._();

  static const Duration quick = Duration(milliseconds: 200);
  static const Duration medium = Duration(milliseconds: 300);
  static const Duration slow = Duration(milliseconds: 400);
  static const Curve curve = Curves.easeOutCubic;

  /// El sistema pide reducir el movimiento (animaciones desactivadas).
  static bool get reduceMotion =>
      WidgetsBinding.instance.accessibilityFeatures.disableAnimations;

  /// Desvanecido suave; sin animación si se pidió reducir movimiento.
  static Widget fade(Widget child, Animation<double> animation) {
    if (reduceMotion) return child;
    return FadeTransition(
      opacity: CurvedAnimation(parent: animation, curve: curve),
      child: child,
    );
  }

  /// Cambio de página con desvanecido.
  static Widget swap(int index, List<Widget> pages) => AnimatedSwitcher(
        duration: reduceMotion ? Duration.zero : medium,
        transitionBuilder: fade,
        child: KeyedSubtree(key: ValueKey(index), child: pages[index]),
      );
}
