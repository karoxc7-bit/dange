import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../l10n/app_language.dart';
import '../l10n/app_strings.dart';
import '../models/export_format.dart';

class LocaleController extends ChangeNotifier {
  LocaleController();

  static const _langKey = 'app_language';
  static const _exportFormatKey = 'export_format';

  AppLanguage _language = AppLanguage.kurdish;
  ExportFormat _exportFormat = ExportFormat.mp3;
  bool _ready = false;

  AppLanguage get language => _language;
  ExportFormat get exportFormat => _exportFormat;
  bool get ready => _ready;
  AppStrings get strings => AppStrings(_language);
  TextDirection get textDirection => _language.direction;
  Locale get locale => Locale(_language.code);

  Future<void> load() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      _language = AppLanguage.fromCode(prefs.getString(_langKey));
      _exportFormat =
          ExportFormat.fromCode(prefs.getString(_exportFormatKey));
    } catch (e, st) {
      debugPrint('LocaleController.load failed: $e\n$st');
      _language = AppLanguage.kurdish;
      _exportFormat = ExportFormat.mp3;
    }
    _ready = true;
    notifyListeners();
  }

  Future<void> setLanguage(AppLanguage language) async {
    if (_language == language) return;
    _language = language;
    notifyListeners();
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_langKey, language.code);
    } catch (e, st) {
      debugPrint('LocaleController.save language failed: $e\n$st');
    }
  }

  Future<void> setExportFormat(ExportFormat format) async {
    if (_exportFormat == format) return;
    _exportFormat = format;
    notifyListeners();
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_exportFormatKey, format.extension);
    } catch (e, st) {
      debugPrint('LocaleController.save export format failed: $e\n$st');
    }
  }
}

extension LocaleContextX on BuildContext {
  LocaleController get locales =>
      Provider.of<LocaleController>(this, listen: false);
  AppStrings get t => Provider.of<LocaleController>(this).strings;
  AppStrings get tWatch =>
      Provider.of<LocaleController>(this, listen: true).strings;
}
