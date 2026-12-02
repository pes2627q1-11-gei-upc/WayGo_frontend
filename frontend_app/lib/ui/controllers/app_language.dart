import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

class AppLanguage extends ValueNotifier<Locale> {
  AppLanguage() : super(defaultLocale);

  static final instance = AppLanguage();
  static const defaultLocale = Locale('es');
  static const labels = {'ca': 'Català', 'es': 'Castellano', 'en': 'English'};
  static const _key = 'waygo_app_language';

  final _storage = const FlutterSecureStorage();

  Future<void> restore() async {
    try {
      final code = await _storage.read(key: _key);
      if (code != null && labels.containsKey(code)) value = Locale(code);
    } catch (error) {
      debugPrint('Could not restore the app language: ${error.runtimeType}');
    }
  }

  Future<void> select(String code) async {
    if (!labels.containsKey(code) || value.languageCode == code) return;
    await _storage.write(key: _key, value: code);
    value = Locale(code);
  }

  static AppLanguage of(BuildContext context) =>
      context
          .dependOnInheritedWidgetOfExactType<AppLanguageScope>()
          ?.language ??
      instance;
}

class AppLanguageScope extends InheritedNotifier<AppLanguage> {
  const AppLanguageScope({
    super.key,
    required AppLanguage language,
    required super.child,
  }) : super(notifier: language);

  AppLanguage get language => notifier!;
}
