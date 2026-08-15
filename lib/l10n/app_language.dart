import 'package:flutter/material.dart';

/// App UI languages: Kurdish (default), Arabic, English.
enum AppLanguage {
  kurdish('ckb', TextDirection.rtl),
  arabic('ar', TextDirection.rtl),
  english('en', TextDirection.ltr);

  const AppLanguage(this.code, this.direction);

  final String code;
  final TextDirection direction;

  /// Label shown in the language picker (always in that language’s script).
  String get nativeLabel => switch (this) {
        AppLanguage.kurdish => 'کوردی',
        AppLanguage.arabic => 'العربية',
        AppLanguage.english => 'English',
      };

  static AppLanguage fromCode(String? code) {
    return AppLanguage.values.firstWhere(
      (l) => l.code == code,
      orElse: () => AppLanguage.kurdish,
    );
  }
}
