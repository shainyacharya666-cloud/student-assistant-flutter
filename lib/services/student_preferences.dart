import 'dart:convert';

import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

class StudentPreferences {
  Future<SharedPreferences> get _store => SharedPreferences.getInstance();

  Future<ThemeMode> loadThemeMode() async {
    final isDark = (await _store).getBool('studentAssistant.darkTheme') ?? true;
    return isDark ? ThemeMode.dark : ThemeMode.light;
  }

  Future<void> saveThemeMode(ThemeMode mode) async {
    await (await _store).setBool(
      'studentAssistant.darkTheme',
      mode == ThemeMode.dark,
    );
  }

  Future<double> loadFontSize(String userId) async =>
      (await _store).getDouble('studentAssistant.fontSize.$userId') ?? 16;

  Future<void> saveFontSize(String userId, double size) async {
    await (await _store).setDouble('studentAssistant.fontSize.$userId', size);
  }

  Future<String?> loadActiveConversation(String userId) async =>
      (await _store).getString('studentAssistant.activeChat.$userId');

  Future<void> saveActiveConversation(String userId, String? id) async {
    final store = await _store;
    if (id == null) {
      await store.remove('studentAssistant.activeChat.$userId');
    } else {
      await store.setString('studentAssistant.activeChat.$userId', id);
    }
  }

  Future<Map<String, String>> loadFavorites(String userId) async {
    final encoded = (await _store).getString(
      'studentAssistant.favorites.$userId',
    );
    if (encoded == null) return {};
    final decoded = jsonDecode(encoded);
    if (decoded is! Map<String, dynamic>) return {};
    return decoded.map((key, value) => MapEntry(key, value as String));
  }

  Future<void> saveFavorites(
    String userId,
    Map<String, String> favorites,
  ) async {
    await (await _store).setString(
      'studentAssistant.favorites.$userId',
      jsonEncode(favorites),
    );
  }
}
