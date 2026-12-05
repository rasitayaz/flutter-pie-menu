// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pie_menu/pie_menu.dart';
import 'package:pie_menu/src/pie_canvas_core.dart';
import 'package:pie_menu/src/pie_provider.dart';

void main() {
  group(PieCanvas, () {
    testWidgets('builds without a Material ancestor', (tester) async {
      await tester.pumpWidget(
        const MediaQuery(
          data: MediaQueryData(),
          child: Directionality(
            textDirection: TextDirection.ltr,
            child: PieCanvas(child: Text('Canvas Child')),
          ),
        ),
      );

      expect(find.text('Canvas Child'), findsOneWidget);
      expect(find.byType(PieProvider), findsOneWidget);
      expect(find.byType(PieCanvasCore), findsOneWidget);
      expect(find.byType(Material), findsNothing);
    });

    testWidgets(
      'does not render PieProvider or PieCanvasCore when accessible navigation '
      'is enabled',
      (tester) async {
        await tester.pumpWidget(
          MaterialApp(
            home: MediaQuery(
              data: const MediaQueryData(accessibleNavigation: true),
              child: PieCanvas(child: const Text('Canvas Child')),
            ),
          ),
        );

        expect(find.text('Canvas Child'), findsOneWidget);
        expect(find.byType(PieProvider), findsNothing);
        expect(find.byType(PieCanvasCore), findsNothing);
      },
    );

    testWidgets('onMenuToggle is called when menu toggles', (tester) async {
      bool menuOpen = false;

      await tester.pumpWidget(
        MaterialApp(
          home: PieCanvas(
            onMenuToggle: (isOpen) {
              menuOpen = isOpen;
            },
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

      // Open menu
      await tester.longPress(find.text('Open Me'));
      await tester.pumpAndSettle();
      expect(menuOpen, isTrue);

      // Close menu by tapping outside.
      await tester.tapAt(const Offset(0, 0));
      await tester.pumpAndSettle();
      expect(menuOpen, isFalse);
    });
  });
}
