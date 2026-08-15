import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import 'controllers/auth_controller.dart';
import 'controllers/editor_controller.dart';
import 'controllers/locale_controller.dart';
import 'controllers/theme_controller.dart';
import 'screens/auth_gate.dart';
import 'services/sqlite_bootstrap.dart';
import 'theme/app_theme.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  bootstrapSqlite();

  await SystemChrome.setPreferredOrientations(const [
    DeviceOrientation.landscapeLeft,
    DeviceOrientation.landscapeRight,
  ]);
  await hideSystemBars();

  final localeController = LocaleController();
  await localeController.load();

  final themeController = ThemeController();
  await themeController.load();
  _applySystemUi(themeController.isDark);

  final authController = AuthController();
  unawaited(authController.bootstrap());

  runApp(
    DengsaziApp(
      localeController: localeController,
      themeController: themeController,
      authController: authController,
    ),
  );
}

void _applySystemUi(bool dark) {
  SystemChrome.setSystemUIOverlayStyle(
    SystemUiOverlayStyle(
      statusBarColor: Colors.transparent,
      statusBarIconBrightness: dark ? Brightness.light : Brightness.dark,
      statusBarBrightness: dark ? Brightness.dark : Brightness.light,
      systemNavigationBarColor: Colors.transparent,
      systemNavigationBarIconBrightness:
          dark ? Brightness.light : Brightness.dark,
      systemNavigationBarDividerColor: Colors.transparent,
    ),
  );
}

Future<void> hideSystemBars() {
  if (defaultTargetPlatform == TargetPlatform.iOS) {
    return SystemChrome.setEnabledSystemUIMode(
      SystemUiMode.manual,
      overlays: const [],
    );
  }
  return SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);
}

class DengsaziApp extends StatefulWidget {
  const DengsaziApp({
    super.key,
    required this.localeController,
    required this.themeController,
    required this.authController,
  });

  final LocaleController localeController;
  final ThemeController themeController;
  final AuthController authController;

  @override
  State<DengsaziApp> createState() => _DengsaziAppState();
}

class _DengsaziAppState extends State<DengsaziApp> with WidgetsBindingObserver {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    widget.themeController.addListener(_onTheme);
  }

  @override
  void dispose() {
    widget.themeController.removeListener(_onTheme);
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  void _onTheme() => _applySystemUi(widget.themeController.isDark);

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      hideSystemBars();
      unawaited(
        widget.authController.refreshEntitlement(silent: true),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return MultiProvider(
      providers: [
        ChangeNotifierProvider.value(value: widget.localeController),
        ChangeNotifierProvider.value(value: widget.themeController),
        ChangeNotifierProvider.value(value: widget.authController),
        ChangeNotifierProvider(
          create: (_) {
            final c = EditorController();
            unawaited(c.initProjects());
            return c;
          },
        ),
      ],
      child: Consumer2<LocaleController, ThemeController>(
        builder: (context, locale, theme, _) {
          return MaterialApp(
            title: locale.strings.appTitle,
            debugShowCheckedModeBanner: false,
            theme: AppTheme.light,
            darkTheme: AppTheme.dark,
            themeMode: theme.mode,
            locale: locale.locale,
            builder: (context, child) {
              return Directionality(
                textDirection: locale.textDirection,
                // Force the whole studio to rebuild when theme flips —
                // most chrome reads AppTheme statics, not Theme.of.
                child: KeyedSubtree(
                  key: ValueKey(theme.mode),
                  child: child ?? const SizedBox.shrink(),
                ),
              );
            },
            home: const AuthGate(),
          );
        },
      ),
    );
  }
}
