import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:dengsazi_pro/controllers/editor_controller.dart';
import 'package:dengsazi_pro/screens/editor_screen.dart';

/// Landscape phones give the editor barely 360–410dp of height, so every state
/// of the workspace has to lay out without overflowing.
Future<void> _pumpAt(
  WidgetTester tester,
  Size size,
  EditorController controller,
) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);

  await tester.pumpWidget(
    ChangeNotifierProvider.value(
      value: controller,
      child: const MaterialApp(home: EditorScreen()),
    ),
  );
  await tester.pump(const Duration(milliseconds: 400));
}

void main() {
  const sizes = <Size>[
    Size(830, 372), // iPhone-class landscape
    Size(892, 411), // Pixel-class landscape
    Size(740, 360), // small Android landscape
    Size(1024, 768), // tablet
    Size(1440, 900), // desktop
    Size(412, 915), // phone portrait
  ];

  testWidgets('editor lays out at every size without overflow', (tester) async {
    final controller = EditorController();
    addTearDown(controller.dispose);

    for (final size in sizes) {
      await _pumpAt(tester, size, controller);
      expect(tester.takeException(), isNull, reason: 'basic noise at $size');

      controller.setNoiseAdvanced(true);
      await tester.pump(const Duration(milliseconds: 400));
      expect(tester.takeException(), isNull, reason: 'advanced noise at $size');
      controller.setNoiseAdvanced(false);
      await tester.pump(const Duration(milliseconds: 400));
    }
  });
}
