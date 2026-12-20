import 'package:flutter/gestures.dart';
import 'package:material_ui/material_ui.dart';

/// Allows dragging lists, PageViews and comic pages with the mouse on Windows.
/// Flutter disables mouse drags by default since 2.5, which makes readers feel
/// broken on desktop.
class DeskScrollBehavior extends MaterialScrollBehavior {
  const DeskScrollBehavior();

  @override
  Set<PointerDeviceKind> get dragDevices => const {
        PointerDeviceKind.touch,
        PointerDeviceKind.mouse,
        PointerDeviceKind.trackpad,
        PointerDeviceKind.stylus,
        PointerDeviceKind.invertedStylus,
      };
}
