import 'package:flutter/gestures.dart';
// ignore: deprecated_member_use
import 'package:flutter/cupertino.dart';
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pie_menu/pie_menu.dart';
import 'package:pie_menu/src/pie_canvas_core.dart';
import 'package:pie_menu/src/pie_provider.dart';

void main() {
  group(PieCanvasCore, () {
    testWidgets('toggles menu based on right click setting', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: PieCanvas(
            theme: const PieTheme(
              rightClickShowsMenu: true,
              leftClickShowsMenu: false,
            ),
            child: Scaffold(
              body: Center(
                child: PieMenu(
                  actions: [
                    PieAction(
                      tooltip: const Text('Action'),
                      onSelect: () {},
                      child: const Icon(Icons.add),
                    ),
                  ],
                  child: const Text('Right Click Me'),
                ),
              ),
            ),
          ),
        ),
      );

      // Verify menu not visible.
      expect(find.byIcon(Icons.add), findsNothing);

      // Left click should not open menu.
      final center = tester.getCenter(find.text('Right Click Me'));
      final leftClickGesture = await tester.createGesture(
        kind: PointerDeviceKind.mouse,
        pointer: 1,
        buttons: kPrimaryMouseButton,
      );
      await leftClickGesture.addPointer(location: center);
      await leftClickGesture.down(center);
      await tester.pumpAndSettle();
      expect(find.byIcon(Icons.add), findsNothing);
      await leftClickGesture.up();
      await leftClickGesture.removePointer();

      // Right click should open menu.
      final rightClickGesture = await tester.createGesture(
        kind: PointerDeviceKind.mouse,
        pointer: 2,
        buttons: kSecondaryMouseButton,
      );
      await rightClickGesture.addPointer(location: center);
      await rightClickGesture.down(center);
      await tester.pumpAndSettle();
      expect(find.byIcon(Icons.add), findsOneWidget);
      await rightClickGesture.up();
      await rightClickGesture.removePointer();
    });

    testWidgets(
      'keeps the closing child on its menu during a page transition',
      (tester) async {
        final navigator = GlobalKey<NavigatorState>();
        final controller = PieMenuController();
        await tester.pumpWidget(
          MaterialApp(
            navigatorKey: navigator,
            builder: (context, child) => PieCanvas(child: child!),
            home: Scaffold(
              body: Center(
                child: PieMenu(
                  controller: controller,
                  actions: [
                    PieAction(
                      tooltip: const Text('Action'),
                      onSelect: () {},
                      child: const Icon(Icons.add),
                    ),
                  ],
                  child: const Text('Menu child'),
                ),
              ),
            ),
          ),
        );

        controller.openMenu();
        await tester.pumpAndSettle();
        expect(find.text('Menu child'), findsNWidgets(2));
        final openLeft = tester.getTopLeft(find.text('Menu child').last).dx;

        controller.closeMenu();
        navigator.currentState!.push(
          CupertinoPageRoute<void>(builder: (_) => const Scaffold()),
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 120));

        final children = find.text('Menu child', skipOffstage: false);
        final menuLeft = tester.getTopLeft(children.first).dx;
        final overlayLeft = tester.getTopLeft(children.last).dx;
        expect(menuLeft, isNot(closeTo(openLeft, 1)));
        expect(overlayLeft, closeTo(menuLeft, 1));
      },
    );

    testWidgets('keeps the open child the size of its menu', (tester) async {
      final controller = PieMenuController();
      final height = ValueNotifier<double>(120);
      await tester.pumpWidget(
        MaterialApp(
          builder: (context, child) => PieCanvas(child: child!),
          home: Scaffold(
            body: Center(
              child: PieMenu(
                controller: controller,
                actions: [
                  PieAction(
                    tooltip: const Text('Action'),
                    onSelect: () {},
                    child: const Icon(Icons.add),
                  ),
                ],
                child: ValueListenableBuilder(
                  valueListenable: height,
                  builder: (context, value, _) => SizedBox(
                    width: 80,
                    height: value,
                    child: const Text('Header'),
                  ),
                ),
              ),
            ),
          ),
        ),
      );

      controller.openMenu();
      await tester.pumpAndSettle();
      final copy = find.text('Header').last;
      expect(
        tester
            .getSize(
              find.ancestor(of: copy, matching: find.byType(SizedBox)).first,
            )
            .height,
        120,
      );

      height.value = 90;
      await tester.pump();
      await tester.pump();
      final menu = find.text('Header').first;
      expect(tester.getTopLeft(copy), tester.getTopLeft(menu));
      expect(
        tester
            .getSize(
              find.ancestor(of: copy, matching: find.byType(SizedBox)).first,
            )
            .height,
        90,
      );
    });

    testWidgets('updates custom theme correctly', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: PieCanvas(
            child: Scaffold(
              body: Center(
                child: PieMenu(
                  theme: const PieTheme(overlayColor: Colors.red),
                  actions: [
                    PieAction(
                      tooltip: const Text('Action'),
                      onSelect: () {},
                      child: const Icon(Icons.add),
                    ),
                  ],
                  child: const Text('Open Me'),
                ),
              ),
            ),
          ),
        ),
      );

      await tester.longPress(find.text('Open Me'));
      await tester.pumpAndSettle();

      final coloredBox = tester.widget<ColoredBox>(
        find
            .descendant(
              of: find.byType(PieCanvasCore),
              matching: find.byType(ColoredBox),
            )
            .first,
      );

      expect(coloredBox.color, Colors.red);
    });

    testWidgets('uses each menu’s animation durations on the same canvas', (
      tester,
    ) async {
      final canvasController = PieCanvasController();
      final animatedMenu = PieMenuController();
      final instantMenu = PieMenuController();
      addTearDown(canvasController.dispose);
      addTearDown(animatedMenu.dispose);
      addTearDown(instantMenu.dispose);

      await tester.pumpWidget(
        MaterialApp(
          home: PieCanvas(
            controller: canvasController,
            child: Scaffold(
              body: Center(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    PieMenu(
                      controller: animatedMenu,
                      actions: [
                        PieAction(
                          tooltip: const Text('Animated action'),
                          onSelect: () {},
                          child: const Icon(Icons.add),
                        ),
                      ],
                      child: const Text('Animated menu'),
                    ),
                    PieMenu(
                      controller: instantMenu,
                      theme: const PieTheme(
                        overlayColor: Colors.red,
                        customAngle: 0,
                        radius: 80,
                        pieBounceDuration: Duration.zero,
                        fadeDuration: Duration.zero,
                      ),
                      actions: [
                        PieAction(
                          tooltip: const Text('Instant action'),
                          onSelect: () {},
                          child: const Icon(Icons.remove),
                        ),
                      ],
                      child: const Text('Instant menu'),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      );

      animatedMenu.openMenu();
      await tester.pumpAndSettle();
      expect(find.byIcon(Icons.add), findsOneWidget);
      canvasController.closeMenu();
      await tester.pumpAndSettle();

      final menuCenter = tester.getCenter(find.text('Instant menu'));
      instantMenu.openMenu();
      // Run the attach timer without advancing either animation.
      await tester.pump(Duration.zero);

      final overlay = find.byWidgetPredicate(
        (widget) => widget is ColoredBox && widget.color == Colors.red,
      );
      expect(overlay, findsOneWidget);
      final opacity = tester.widget<Opacity>(
        find.ancestor(of: overlay, matching: find.byType(Opacity)).first,
      );
      expect(opacity.opacity, 1);

      final actionCenter = tester.getCenter(find.byIcon(Icons.remove));
      expect(actionCenter.dx, closeTo(menuCenter.dx + 80, 0.01));
      expect(actionCenter.dy, closeTo(menuCenter.dy, 0.01));
    });

    testWidgets('renders OverlayPainter when style is around', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: PieCanvas(
            child: Scaffold(
              body: Center(
                child: PieMenu(
                  theme: const PieTheme(
                    overlayStyle: PieOverlayStyle.around,
                    overlayColor: Colors.blue,
                  ),
                  actions: [
                    PieAction(
                      tooltip: const Text('Action'),
                      onSelect: () {},
                      child: const Icon(Icons.add),
                    ),
                  ],
                  child: const Text('Open Me'),
                ),
              ),
            ),
          ),
        ),
      );

      await tester.longPress(find.text('Open Me'));
      await tester.pumpAndSettle();

      final customPaintFinder = find.descendant(
        of: find.byType(PieCanvasCore),
        matching: find.byWidgetPredicate((widget) {
          return widget is CustomPaint && widget.painter is OverlayPainter;
        }),
      );

      expect(customPaintFinder, findsOneWidget);

      final customPaint = tester.widget<CustomPaint>(customPaintFinder);
      final painter = customPaint.painter as OverlayPainter;
      expect(painter.color, Colors.blue);
    });

    testWidgets('closeMenu checks for correct menu key', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: PieCanvas(
            child: Scaffold(
              body: Center(
                child: PieMenu(
                  actions: [
                    PieAction(
                      tooltip: const Text('Action'),
                      onSelect: () {},
                      child: const Icon(Icons.add),
                    ),
                  ],
                  child: const Text('Open Me'),
                ),
              ),
            ),
          ),
        ),
      );

      // Open the menu.
      await tester.longPress(find.text('Open Me'));
      await tester.pumpAndSettle();
      expect(find.byIcon(Icons.add), findsOneWidget);

      final canvasCoreState = tester.state<PieCanvasCoreState>(
        find.byType(PieCanvasCore),
      );
      final notifier = PieNotifier.of(canvasCoreState.context);
      final validKey = notifier.state.menuKey;
      expect(validKey, isNotNull);

      // Verify menu is open and visible.
      expect(notifier.state.menuOpen, isTrue);

      // Try closing with valid key.
      canvasCoreState.closeMenu(validKey!);
      await tester.pumpAndSettle();

      expect(notifier.state.menuOpen, isFalse);

      // Re-open and try closing with invalid key.
      final triggerFinder = find.descendant(
        of: find.byType(PieMenu),
        matching: find.text('Open Me'),
      );
      await tester.longPress(triggerFinder);
      await tester.pumpAndSettle();
      expect(notifier.state.menuOpen, isTrue);

      canvasCoreState.closeMenu(UniqueKey());
      await tester.pumpAndSettle();
      expect(notifier.state.menuOpen, isTrue); // Should still be open.
    });
  });
}
