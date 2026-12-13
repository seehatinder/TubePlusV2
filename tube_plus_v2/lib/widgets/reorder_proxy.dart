import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

/// Triggers haptic feedback when a reorder drag begins and the item is ready
/// to move.
void onReorderDragStart(int _) {
  HapticFeedback.mediumImpact();
}

/// Highlights a dragged item once it is lifted and ready to move with a color
/// tint, glowing teal border, elevation, and scale.
Widget buildReorderProxyDecorator(
  Widget child,
  int index,
  Animation<double> animation,
) {
  return AnimatedBuilder(
    animation: animation,
    builder: (context, child) {
      final colorScheme = Theme.of(context).colorScheme;
      final t = Curves.easeOut.transform(animation.value);
      return Transform.scale(
        scale: 1.0 + (0.04 * t),
        child: Material(
          elevation: 14 * t,
          color: Color.lerp(
            Colors.transparent,
            colorScheme.secondary.withValues(alpha: 0.14),
            t,
          ),
          borderRadius: BorderRadius.circular(14),
          shadowColor: colorScheme.secondary.withValues(alpha: 0.45),
          child: DecoratedBox(
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(14),
              border: Border.all(
                color: colorScheme.secondary.withValues(alpha: t),
                width: 2.5,
              ),
            ),
            child: child,
          ),
        ),
      );
    },
    child: child,
  );
}
