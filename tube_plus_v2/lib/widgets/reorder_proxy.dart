import 'package:material_ui/material_ui.dart';

/// Highlights a dragged item during reordering with elevation, scale, and an
/// accent border so it is immediately clear when the item is lifted and moving.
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
        scale: 1.0 + (0.02 * t),
        child: Material(
          elevation: 8 * t,
          color: Colors.transparent,
          borderRadius: BorderRadius.circular(14),
          shadowColor: colorScheme.primary.withValues(alpha: 0.35),
          child: DecoratedBox(
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(14),
              border: Border.all(
                color: colorScheme.primary.withValues(alpha: t),
                width: 2,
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
