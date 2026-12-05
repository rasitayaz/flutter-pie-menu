import 'package:flutter/widgets.dart';
import 'package:pie_menu/src/pie_canvas_controller.dart';
import 'package:pie_menu/src/pie_canvas_core.dart';
import 'package:pie_menu/src/pie_menu.dart';
import 'package:pie_menu/src/pie_menu_core.dart';
import 'package:pie_menu/src/pie_provider.dart';
import 'package:pie_menu/src/pie_theme.dart';

/// An ancestor widget that is required for any [PieMenu] to function.
///
/// If menu content requires a Material ancestor, wrap the canvas or that
/// content in a Material widget.
class PieCanvas extends StatefulWidget {
  const PieCanvas({
    super.key,
    this.theme = const PieTheme(),
    this.onMenuToggle,
    this.controller,
    required this.child,
  });

  /// Controller for a [PieCanvas] to perform actions programmatically.
  final PieCanvasController? controller;

  /// Widget to display behind the canvas.
  final Widget child;

  /// The theme to use for any descendant [PieMenu]
  /// if not overridden by the menu itself.
  final PieTheme theme;

  /// Functional callback triggered when
  /// any descendant [PieMenu] opens or closes.
  final Function(bool menuOpen)? onMenuToggle;

  @override
  State<PieCanvas> createState() => _PieCanvasState();
}

class _PieCanvasState extends State<PieCanvas> {
  /// Key for the [PieCanvasCore] widget, [PieMenuCore] needs this
  /// to attach itself to the canvas.
  final _canvasCoreKey = GlobalKey<PieCanvasCoreState>();

  /// Notifies both [PieCanvasCore] and [PieMenuCore] for shared state changes.
  late final _notifier = PieNotifier(canvasCoreKey: _canvasCoreKey);

  @override
  Widget build(BuildContext context) {
    if (MediaQuery.accessibleNavigationOf(context)) return widget.child;

    return PieProvider(
      notifier: _notifier,
      builder: (context) {
        return PieCanvasCore(
          key: _canvasCoreKey,
          onMenuToggle: widget.onMenuToggle,
          theme: widget.theme,
          controller: widget.controller,
          child: widget.child,
        );
      },
    );
  }
}
