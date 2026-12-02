import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// الوضع الفاتح / الليلي / حسب النظام، محفوظ على الجهاز.
/// مرتبط بـ: app.dart (themeMode)، شاشة الإعدادات.
class ThemeController extends ChangeNotifier {
  ThemeMode mode = ThemeMode.system;

  Future<void> load() async {
    final v = (await SharedPreferences.getInstance()).getString('theme_mode');
    mode = ThemeMode.values.firstWhere((m) => m.name == v, orElse: () => ThemeMode.system);
    notifyListeners();
  }

  Future<void> set(ThemeMode m) async {
    mode = m;
    notifyListeners();
    (await SharedPreferences.getInstance()).setString('theme_mode', m.name);
  }
}
