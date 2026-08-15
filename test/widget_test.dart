import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:dengsazi_pro/controllers/auth_controller.dart';
import 'package:dengsazi_pro/controllers/locale_controller.dart';
import 'package:dengsazi_pro/controllers/theme_controller.dart';
import 'package:dengsazi_pro/main.dart';

void main() {
  testWidgets('App gate loads without Supabase config', (tester) async {
    final locale = LocaleController();
    final theme = ThemeController();
    await theme.load();
    final auth = AuthController();
    await auth.bootstrap();
    await tester.pumpWidget(
      DengsaziApp(
        localeController: locale,
        themeController: theme,
        authController: auth,
      ),
    );
    await tester.pump();
    expect(find.byType(MaterialApp), findsOneWidget);
  });
}
