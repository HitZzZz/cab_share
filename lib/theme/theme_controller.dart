import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Holds the light / dark / system choice and remembers it between launches.
class ThemeController extends ValueNotifier<ThemeMode> {
  ThemeController._(this._prefs, ThemeMode mode) : super(mode);

  static const _key = 'themeMode';
  static late final ThemeController instance;
  final SharedPreferences _prefs;

  static Future<void> init() async {
    final prefs = await SharedPreferences.getInstance();
    final index = prefs.getInt(_key) ?? ThemeMode.system.index;
    instance = ThemeController._(prefs, ThemeMode.values[index]);
  }

  Future<void> setMode(ThemeMode mode) async {
    value = mode;
    await _prefs.setInt(_key, mode.index);
  }
}
