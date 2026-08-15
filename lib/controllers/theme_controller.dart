import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../theme/app_palette.dart';
import '../theme/app_theme.dart';

class ThemeController extends ChangeNotifier {
  ThemeController();

  static const _key = 'app_theme_mode';

  /// Singleton bridge so [AppTheme] color getters stay reactive.
  static ThemeController? _instance;
  static ThemeController get instance {
    final i = _instance;
    if (i == null) {
      throw StateError('ThemeController not initialized');
    }
    return i;
  }

  ThemeMode _mode = ThemeMode.dark;
  bool _ready = false;

  ThemeMode get mode => _mode;
  bool get ready => _ready;
  bool get isDark => _mode == ThemeMode.dark;
  AppPalette get palette => isDark ? AppPalette.dark : AppPalette.light;

  Future<void> load() async {
    _instance = this;
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_key);
      if (raw == 'light') {
        _mode = ThemeMode.light;
      } else if (raw == 'dark') {
        _mode = ThemeMode.dark;
      } else {
        _mode = ThemeMode.dark;
      }
    } catch (e, st) {
      debugPrint('ThemeController.load failed: $e\n$st');
      _mode = ThemeMode.dark;
    }
    AppTheme.bind(this);
    _ready = true;
    notifyListeners();
  }

  Future<void> setDark(bool dark) async {
    final next = dark ? ThemeMode.dark : ThemeMode.light;
    if (_mode == next) return;
    _mode = next;
    AppTheme.bind(this);
    notifyListeners();
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_key, dark ? 'dark' : 'light');
    } catch (e, st) {
      debugPrint('ThemeController.save failed: $e\n$st');
    }
  }

  Future<void> toggle() => setDark(!isDark);
}
