import 'dart:async';
import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:pie_menu/src/bouncing_widget.dart';
import 'package:pie_menu/src/pie_action.dart';
import 'package:pie_menu/src/pie_button.dart';
import 'package:pie_menu/src/pie_canvas.dart';
import 'package:pie_menu/src/pie_canvas_controller.dart';
import 'package:pie_menu/src/pie_delegate.dart';
import 'package:pie_menu/src/pie_menu.dart';
import 'package:pie_menu/src/pie_menu_event.dart';
import 'package:pie_menu/src/pie_provider.dart';
import 'package:pie_menu/src/pie_theme.dart';
import 'package:pie_menu/src/platform/base.dart';
import 'package:vector_math/vector_math.dart' hide Colors;

/// Controls functionality and appearance of [PieCanvas].
class PieCanvasCore extends StatefulWidget {
  const PieCanvasCore({
    super.key,
    required this.onMenuToggle,
    required this.theme,
    this.controller,
    required this.child,
  });

  final Function(bool menuOpen)? onMenuToggle;
  final PieTheme theme;
  final PieCanvasController? controller;
  final Widget child;

  @override
  PieCanvasCoreState createState() => PieCanvasCoreState();
}

class PieCanvasCoreState extends State<PieCanvasCore>
    with TickerProviderStateMixin, WidgetsBindingObserver {
  /// Controls platform-specific functionality, used to handle right-clicks.
  final _platform = BasePlatform();

  /// Controls [_buttonBounceAnimation].
  late final _buttonBounceController = AnimationController(
    duration: _theme.pieBounceDuration,
    vsync: this,
  );

  /// Bouncing animation for the [PieButton]s.
  late final _buttonBounceAnimation = Tween(begin: 0.0, end: 1.0).animate(
    CurvedAnimation(parent: _buttonBounceController, curve: Curves.elasticOut),
  );

  /// Controls [_fadeAnimation].
  late final _fadeController = AnimationController(
    duration: _theme.fadeDuration,
    vsync: this,
  );

  /// Fade animation for the canvas and current menu.
  late final _fadeAnimation = Tween(
    begin: 0.0,
    end: 1.0,
  ).animate(CurvedAnimation(parent: _fadeController, curve: Curves.ease));

  /// Whether menu child is currently pressed.
  var _pressed = false;

  /// Whether menu child is pressed again while a menu is open.
  var _pressedAgain = false;

  /// Current pointer offset.
  var _pointerOffset = Offset.zero;

  /// Pointer offset relative to the menu.
  var _localPointerOffset = Offset.zero;

  /// Initially pressed offset.
  var _pressedOffset = Offset.zero;

  /// Actions of the current [PieMenu].
  var _actions = <PieAction>[];

  /// Starts when the pointer is down,
  /// is triggered after the delay duration specified in [PieTheme],
  /// and gets cancelled when the pointer is up.
  Timer? _attachTimer;

  /// Starts when the pointer is up,
  /// is triggered after the fade duration specified in [PieTheme],
  /// and gets cancelled when the pointer is down again.
  Timer? _detachTimer;

  /// Functional callback triggered when the current menu opens or closes.
  Function(bool menuOpen)? _onMenuToggle;

  /// Size of the screen. Used to close the menu when the screen size changes.
  var _physicalSize = PlatformDispatcher.instance.views.first.physicalSize;

  /// Theme of the current [PieMenu].
  ///
  /// If the [PieMenu] does not have a theme, [PieCanvas] theme is used.
  late PieTheme _theme;

  /// Stream subscription for right-clicks.
  dynamic _contextMenuSubscription;

  /// RenderBox of the current menu.
  RenderBox? _menuRenderBox;

  /// Places the overlay copy of the child on the current menu, which keeps it
  /// there when the menu moves, such as during a page transition.
  LayerLink? _menuLayerLink;

  /// Size of the current menu as last laid out, which can change while the
  /// menu is shown, such as a header stretching back after an overscroll.
  Size? _menuSize;

  /// Whether [_followMenuSize] is waiting for the next frame.
  var _followingMenuSize = false;

  /// Child widget of the current menu.
  Widget? _menuChild;

  /// Bounce animation for the child widget of the current menu.
  Animation<double>? _childBounceAnimation;

  /// Tooltip widget of the currently hovered action.
  Widget? _tooltip;

  /// Controls the shared state.
  PieNotifier get _notifier => PieNotifier.of(context);

  /// Current shared state.
  PieState get _state => _notifier.state;

  /// Offset of the canvas relative to the screen.
  var _canvasOffset = Offset.zero;

  /// RenderBox of the canvas.
  RenderBox? get _canvasRenderBox {
    final object = context.findRenderObject();
    return object is RenderBox && object.hasSize ? object : null;
  }

  Size get _canvasSize => _canvasRenderBox?.size ?? Size.zero;

  double get cw => _canvasSize.width;
  double get ch => _canvasSize.height;

  double get cx => _canvasOffset.dx;
  double get cy => _canvasOffset.dy;

  double get px => _pointerOffset.dx - cx;
  double get py => _pointerOffset.dy - cy;

  double get _angleDiff {
    final customAngleDiff = _theme.customAngleDiff;
    if (customAngleDiff != null) return customAngleDiff;

    final tangent = (_theme.buttonSize / 2 + _theme.spacing) / _theme.radius;
    final angleInRadians = 2 * asin(tangent);
    return degrees(angleInRadians);
  }

  /// Angle of the first [PieButton] in degrees.
  double get _baseAngle {
    final arc = (_actions.length - 1) * _angleDiff;
    final customAngle = _theme.customAngle;

    if (customAngle != null) {
      switch (_theme.customAngleAnchor) {
        case PieAnchor.start:
          return customAngle;
        case PieAnchor.center:
          return customAngle + arc / 2;
        case PieAnchor.end:
          return customAngle + arc;
      }
    }

    final mediaQuery = MediaQuery.of(context);
    final padding = mediaQuery.padding;
    final size = mediaQuery.size;

    final cx = this.cx < padding.left ? padding.left : this.cx;
    final cy = this.cy < padding.top ? padding.top : this.cy;
    final cw = this.cx + this.cw > size.width - padding.right
        ? size.width - padding.right - cx
        : this.cw;
    final ch = this.cy + this.ch > size.height - padding.bottom
        ? size.height - padding.bottom - cy
        : this.ch;

    final px = _pointerOffset.dx - cx;
    final py = _pointerOffset.dy - cy;

    final p = Offset(px, py);
    final distanceFactor = min(1, (cw / 2 - px) / (cw / 2));
    final safeDistance = _theme.radius + _theme.buttonSize;

    double angleBetween(Offset o1, Offset o2) {
      final slope = (o2.dy - o1.dy) / (o2.dx - o1.dx);
      return degrees(atan(slope));
    }

    if ((ch >= 2 * safeDistance && py < safeDistance) ||
        (ch < 2 * safeDistance && py < ch / 2)) {
      final o = px < cw / 2 ? const Offset(0, 0) : Offset(cw, 0);
      return arc / 2 - 90 + angleBetween(o, p);
    } else if (py > ch - safeDistance && (px < cw * 2 / 5 || px > cw * 3 / 5)) {
      final o = px < cw / 2 ? Offset(0, ch) : Offset(cw, ch);
      return arc / 2 + 90 + angleBetween(o, p);
    } else {
      return arc / 2 + 90 - 90 * distanceFactor;
    }
  }

  double _getActionAngle(int index) {
    return radians(_baseAngle - _theme.angleOffset - _angleDiff * index);
  }

  Offset _getActionOffset(int index) {
    final angle = _getActionAngle(index);
    return Offset(
      _pointerOffset.dx + _theme.radius * cos(angle),
      _pointerOffset.dy - _theme.radius * sin(angle),
    );
  }

  @override
  void initState() {
    super.initState();
    _theme = widget.theme;
    WidgetsBinding.instance.addObserver(this);
    widget.controller?.addListener(_handleControllerEvent);
  }

  @override
  void didUpdateWidget(PieCanvasCore oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.controller != oldWidget.controller) {
      oldWidget.controller?.removeListener(_handleControllerEvent);
      widget.controller?.addListener(_handleControllerEvent);
    }
  }

  @override
  void dispose() {
    _buttonBounceController.dispose();
    _fadeController.dispose();
    _attachTimer?.cancel();
    _detachTimer?.cancel();
    widget.controller?.removeListener(_handleControllerEvent);
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  void _handleControllerEvent() {
    final controller = widget.controller;
    if (controller == null) return;

    final event = controller.value;
    if (event is PieMenuCloseEvent && _state.menuOpen) {
      _notifier.update(menuOpen: false);
      _notifyToggleListeners(menuOpen: false);
      _detachMenu(animate: event.animate);
    }
  }

  @override
  void didChangeMetrics() {
    super.didChangeMetrics();
    if (mounted && _state.menuOpen) {
      final prevSize = _physicalSize;
      _physicalSize = PlatformDispatcher.instance.views.first.physicalSize;
      if (prevSize != _physicalSize) {
        _notifier.update(menuOpen: false, clearMenuKey: true);
        _notifyToggleListeners(menuOpen: false);
        _detachMenu(animate: false);
      }
    }
  }

  void _followMenuSize() {
    if (_followingMenuSize) return;
    _followingMenuSize = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _followingMenuSize = false;
      if (!mounted || (!_state.menuOpen && _fadeController.value == 0)) return;
      final menuBox = _menuRenderBox;
      if (menuBox != null && menuBox.attached && menuBox.hasSize) {
        if (menuBox.size != _menuSize) {
          setState(() => _menuSize = Size.copy(menuBox.size));
        }
      }
      _followMenuSize();
    });
  }

  @override
  Widget build(BuildContext context) {
    if (_state.menuOpen || _fadeController.value > 0) _followMenuSize();
    if (_state.menuOpen) {
      final canvasBox = _canvasRenderBox;
      _canvasOffset = canvasBox != null && canvasBox.attached
          ? canvasBox.localToGlobal(Offset.zero)
          : Offset.zero;
    }

    final menuRenderBox = _menuRenderBox;
    final menuLayerLink = _menuLayerLink;
    final menuSize = _menuSize;
    final hoveredAction = _state.hoveredAction;
    if (hoveredAction != null) {
      _tooltip = _actions[hoveredAction].tooltip;
    }

    final absorbGestures = _state.menuOpen;

    return PopScope(
      canPop: !_state.menuOpen,
      onPopInvokedWithResult: (didPop, result) {
        if (didPop) return;
        if (_state.menuOpen) {
          _notifier.update(menuOpen: false);
          _notifyToggleListeners(menuOpen: false);
          _detachMenu();
        }
      },
      child: GestureDetector(
        behavior: HitTestBehavior.translucent,
        onVerticalDragUpdate: absorbGestures ? (_) {} : null,
        onHorizontalDragUpdate: absorbGestures ? (_) {} : null,
        child: MouseRegion(
          cursor: hoveredAction != null
              ? SystemMouseCursors.click
              : SystemMouseCursors.basic,
          child: Stack(
            children: [
              Listener(
                behavior: HitTestBehavior.translucent,
                onPointerDown: (event) => _pointerDown(event.position),
                onPointerMove: (event) => _pointerMove(event.position),
                onPointerHover: _state.menuOpen
                    ? (event) => _pointerMove(event.position)
                    : null,
                onPointerUp: (event) => _pointerUp(event.position),
                child: IgnorePointer(
                  ignoring: _state.menuOpen,
                  child: widget.child,
                ),
              ),
              IgnorePointer(
                child: AnimatedBuilder(
                  animation: _fadeAnimation,
                  builder: (context, child) {
                    return Opacity(opacity: _fadeAnimation.value, child: child);
                  },
                  child: Stack(
                    children: [
                      //* overlay start *//
                      if (menuRenderBox != null &&
                          menuRenderBox.attached &&
                          menuLayerLink != null &&
                          menuSize != null)
                        ...() {
                          switch (_theme.overlayStyle) {
                            case PieOverlayStyle.around:
                              return [
                                Positioned(
                                  left: 0,
                                  top: 0,
                                  child: CompositedTransformFollower(
                                    link: menuLayerLink,
                                    showWhenUnlinked: false,
                                    child: CustomPaint(
                                      size: menuSize,
                                      painter: OverlayPainter(
                                        color: _theme.effectiveOverlayColor,
                                        menuSize: menuSize,
                                        canvasSize: _canvasSize,
                                      ),
                                    ),
                                  ),
                                ),
                              ];
                            case PieOverlayStyle.behind:
                              final bounceAnimation = _childBounceAnimation;

                              return [
                                Positioned.fill(
                                  child: ColoredBox(
                                    color: _theme.effectiveOverlayColor,
                                  ),
                                ),
                                Positioned(
                                  left: 0,
                                  top: 0,
                                  child: CompositedTransformFollower(
                                    link: menuLayerLink,
                                    showWhenUnlinked: false,
                                    child: AnimatedOpacity(
                                      opacity:
                                          _state.menuOpen &&
                                              _state.hoveredAction != null
                                          ? _theme.childOpacityOnButtonHover
                                          : 1,
                                      duration: _theme.hoverDuration,
                                      curve: Curves.ease,
                                      child: SizedBox.fromSize(
                                        size: menuSize,
                                        child:
                                            _theme.childBounceEnabled &&
                                                bounceAnimation != null
                                            ? BouncingWidget(
                                                theme: _theme,
                                                animation: bounceAnimation,
                                                pressedOffset:
                                                    _localPointerOffset,
                                                child:
                                                    _menuChild ??
                                                    const SizedBox(),
                                              )
                                            : _menuChild,
                                      ),
                                    ),
                                  ),
                                ),
                              ];
                          }
                        }(),
                      //* overlay end *//

                      //* tooltip start *//
                      () {
                        final tooltipAlignment = _theme.tooltipCanvasAlignment;

                        Widget child = AnimatedOpacity(
                          opacity: hoveredAction != null ? 1 : 0,
                          duration: _theme.hoverDuration,
                          curve: Curves.ease,
                          child: Padding(
                            padding: _theme.tooltipPadding,
                            child: DefaultTextStyle.merge(
                              textAlign:
                                  _theme.tooltipTextAlign ??
                                  (px < cw / 2
                                      ? TextAlign.right
                                      : TextAlign.left),
                              style:
                                  TextStyle(
                                        fontSize: 32,
                                        fontWeight: FontWeight.bold,
                                        color:
                                            _theme.brightness ==
                                                Brightness.light
                                            ? const Color(0xFF000000)
                                            : const Color(0xFFFFFFFF),
                                      )
                                      .merge(widget.theme.tooltipTextStyle)
                                      .merge(_theme.tooltipTextStyle),
                              child: _tooltip ?? const SizedBox(),
                            ),
                          ),
                        );

                        if (_theme.tooltipUseFittedBox) {
                          child = FittedBox(child: child);
                        }

                        if (tooltipAlignment != null) {
                          return Align(
                            alignment: tooltipAlignment,
                            child: child,
                          );
                        } else {
                          final offsets = [
                            _pointerOffset,
                            for (var i = 0; i < _actions.length; i++)
                              _getActionOffset(i),
                          ];

                          double? getTopDistance() {
                            if (py >= ch / 2) return null;

                            final dyMax = offsets
                                .map((o) => o.dy)
                                .reduce((dy1, dy2) => max(dy1, dy2));

                            return dyMax - cy + _theme.buttonSize / 2;
                          }

                          double? getBottomDistance() {
                            if (py < ch / 2) return null;

                            final dyMin = offsets
                                .map((o) => o.dy)
                                .reduce((dy1, dy2) => min(dy1, dy2));

                            return ch - dyMin + cy + _theme.buttonSize / 2;
                          }

                          return Positioned(
                            top: getTopDistance(),
                            bottom: getBottomDistance(),
                            left: 0,
                            right: 0,
                            child: Align(
                              alignment: px < cw / 2
                                  ? Alignment.centerRight
                                  : Alignment.centerLeft,
                              child: child,
                            ),
                          );
                        }
                      }(),
                      //* tooltip end *//

                      //* action buttons start *//
                      Flow(
                        delegate: PieDelegate(
                          bounceAnimation: _buttonBounceAnimation,
                          pointerOffset: _pointerOffset,
                          canvasOffset: _canvasOffset,
                          baseAngle: _baseAngle,
                          angleDiff: _angleDiff,
                          theme: _theme,
                        ),
                        children: [
                          DecoratedBox(
                            decoration:
                                _theme.pointerDecoration ??
                                BoxDecoration(
                                  shape: BoxShape.circle,
                                  border: Border.all(
                                    color:
                                        _theme.pointerColor ??
                                        (_theme.brightness == Brightness.light
                                            ? const Color(
                                                0xFF000000,
                                              ).withValues(alpha: 0.35)
                                            : const Color(
                                                0xFFFFFFFF,
                                              ).withValues(alpha: 0.5)),
                                    width: 4,
                                  ),
                                ),
                          ),
                          for (int i = 0; i < _actions.length; i++)
                            PieButton(
                              theme: _theme,
                              action: _actions[i],
                              angle: _getActionAngle(i),
                              hovered: i == hoveredAction,
                            ),
                        ],
                      ),
                      //* action buttons end *//
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _notifyToggleListeners({required bool menuOpen}) {
    _onMenuToggle?.call(menuOpen);
    widget.onMenuToggle?.call(menuOpen);
  }

  bool _isBeyondPointerBounds(Offset offset) {
    return (_pressedOffset - offset).distance > _theme.pointerSize / 2;
  }

  void attachMenu({
    required bool rightClicked,
    required RenderBox renderBox,
    required LayerLink layerLink,
    required Widget child,
    required Animation<double>? bounceAnimation,
    required Key menuKey,
    required List<PieAction> actions,
    required PieTheme theme,
    required Function(bool menuOpen)? onMenuToggle,
    required Offset? offset,
    required Alignment? menuAlignment,
    required Offset? menuDisplacement,
  }) {
    assert(
      offset != null || menuAlignment != null,
      'Offset or alignment must be provided.',
    );

    _theme = theme;

    _contextMenuSubscription = _platform.listenContextMenu(
      shouldPreventDefault: rightClicked,
    );

    _attachTimer?.cancel();
    _detachTimer?.cancel();

    if (!_pressed) {
      _pressed = true;

      menuAlignment ??= _theme.menuAlignment;
      menuDisplacement ??= _theme.menuDisplacement;

      if (menuAlignment != null) {
        _pointerOffset = renderBox.localToGlobal(
          renderBox.size.center(
            Offset(
              menuAlignment.x * renderBox.size.width / 2,
              menuAlignment.y * renderBox.size.height / 2,
            ),
          ),
        );
      } else if (offset != null) {
        _pointerOffset = offset;
      }

      _pointerOffset += menuDisplacement;
      _pressedOffset = offset ?? _pointerOffset;
      _localPointerOffset = renderBox.globalToLocal(_pointerOffset);

      _attachTimer = Timer(Duration.zero, () {
        _detachTimer?.cancel();

        _buttonBounceController
          ..duration = _theme.pieBounceDuration
          ..forward(from: 0);
        _fadeController
          ..duration = _theme.fadeDuration
          ..forward(from: 0);

        _menuRenderBox = renderBox;
        _menuLayerLink = layerLink;
        _menuSize = renderBox.hasSize ? Size.copy(renderBox.size) : null;
        _menuChild = child;
        _childBounceAnimation = bounceAnimation;
        _onMenuToggle = onMenuToggle;
        _actions = actions;
        _tooltip = null;

        _notifier.update(
          menuOpen: true,
          menuKey: menuKey,
          clearHoveredAction: true,
        );

        _notifyToggleListeners(menuOpen: true);
      });
    }
  }

  /// Closes the currently attached menu if the given [menuKey] matches.
  void closeMenu(Key menuKey, {bool animate = true}) {
    if (menuKey == _notifier.state.menuKey) {
      _detachMenu(animate: animate);
    }
  }

  void _detachMenu({bool animate = true}) {
    final subscription = _contextMenuSubscription;
    if (subscription is StreamSubscription) subscription.cancel();

    if (animate) {
      _fadeController.reverse();
    } else {
      _fadeController.animateTo(0, duration: Duration.zero);
    }

    _detachTimer = Timer(animate ? _theme.fadeDuration : Duration.zero, () {
      _attachTimer?.cancel();
      _pressed = false;
      _pressedAgain = false;

      if (!mounted) return;

      _notifier.update(
        clearMenuKey: true,
        menuOpen: false,
        clearHoveredAction: true,
      );
    });
  }

  void _pointerDown(Offset offset) {
    if (!mounted) return;

    if (_state.menuOpen) {
      _pressedAgain = true;
      _pointerMove(offset);
    }
  }

  void _pointerUp(Offset offset) {
    if (!mounted) return;

    if (_state.menuOpen) {
      if (_pressedAgain || _isBeyondPointerBounds(offset)) {
        final hoveredAction = _state.hoveredAction;

        if (hoveredAction != null) {
          _actions[hoveredAction].onSelect();
        }

        _notifier.update(menuOpen: false);
        _notifyToggleListeners(menuOpen: false);

        _detachMenu();
      }
    } else if (!_theme.regularPressShowsMenu) {
      _detachMenu();
    }

    _pressed = false;
    _pressedAgain = false;
    _pressedOffset = _pointerOffset;
  }

  void _pointerMove(Offset offset) {
    if (!mounted) return;

    if (_state.menuOpen) {
      void hover(int? action) {
        if (_state.hoveredAction != action) {
          _notifier.update(
            hoveredAction: action,
            clearHoveredAction: action == null,
          );
        }
      }

      final withinSafeDistance = (_pressedOffset - offset).distance < 8;

      if (_pressedOffset != _pointerOffset && !withinSafeDistance) {
        _pressedOffset = _pointerOffset;
      }

      final pointerDistance = (_pointerOffset - offset).distance;

      if (withinSafeDistance ||
          pointerDistance < _theme.radius - _theme.buttonSize * 0.5 ||
          pointerDistance > _theme.radius + _theme.buttonSize * 0.8) {
        hover(null);
      } else {
        var closestDistance = double.infinity;
        var closestAction = 0;

        for (var i = 0; i < _actions.length; i++) {
          final actionOffset = _getActionOffset(i);
          final distance = (actionOffset - offset).distance;
          if (distance < closestDistance) {
            closestDistance = distance;
            closestAction = i;
          }
        }

        hover(closestDistance < _theme.buttonSize * 0.8 ? closestAction : null);
      }
    } else if (_pressed && _isBeyondPointerBounds(offset)) {
      _detachMenu(animate: false);
    }
  }
}

/// Paints the overlay around the menu, from the menu's own position.
class OverlayPainter extends CustomPainter {
  const OverlayPainter({
    required this.color,
    required this.menuSize,
    required this.canvasSize,
  });

  final Color color;
  final Size menuSize;

  /// Wherever the menu is, extending this far past it covers the canvas.
  final Size canvasSize;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint();
    paint.color = color;

    final path = Path();
    path.addRect(
      Rect.fromLTRB(
        -canvasSize.width,
        -canvasSize.height,
        menuSize.width + canvasSize.width,
        menuSize.height + canvasSize.height,
      ),
    );
    path.addRect(Offset.zero & menuSize);
    path.fillType = PathFillType.evenOdd;

    canvas.drawPath(path, paint);
  }

  @override
  bool shouldRepaint(OverlayPainter oldDelegate) =>
      color != oldDelegate.color ||
      menuSize != oldDelegate.menuSize ||
      canvasSize != oldDelegate.canvasSize;
}
