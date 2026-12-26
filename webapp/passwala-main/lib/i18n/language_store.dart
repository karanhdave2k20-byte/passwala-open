import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../theme/pass_theme.dart';

/// The languages the app can show.
enum AppLanguage {
  english('en', 'English', 'English'),
  hindi('hi', 'Hindi', 'हिन्दी'),
  gujarati('gu', 'Gujarati', 'ગુજરાતી');

  const AppLanguage(this.code, this.label, this.native);
  final String code;
  final String label;
  final String native;

  static AppLanguage fromCode(String? code) => AppLanguage.values.firstWhere(
    (l) => l.code == code,
    orElse: () => AppLanguage.english,
  );
}

/// The language the user picked. Saved on the phone, so it stays after the
/// app is closed. Screens redraw when it changes.
class LanguageStore extends ChangeNotifier {
  LanguageStore._();
  static final LanguageStore instance = LanguageStore._();

  static const _key = 'app_language';
  AppLanguage _language = AppLanguage.english;
  AppLanguage get language => _language;

  Future<void> load() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      _language = AppLanguage.fromCode(prefs.getString(_key));
    } catch (_) {
      _language = AppLanguage.english;
    }
  }

  Future<void> set(AppLanguage language) async {
    if (language == _language) return;
    _language = language;
    notifyListeners();
    PassTheme.instance.redraw();
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_key, language.code);
    } catch (_) {}
  }
}
