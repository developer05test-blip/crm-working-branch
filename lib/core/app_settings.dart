import 'package:flutter/material.dart';
import 'package:flutter_riverpod/legacy.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Dashboard layouts the user can pick in Settings.
enum DashboardStyle {
  classic('Classic', 'Agenda cards, overview tiles and quick access'),
  compact('Compact', 'Numbers first: stat grid and shortcuts, less scrolling'),
  focus('Focus', 'Today at a glance with a progress ring and task chips'),
  rn('Sellxpert RN', 'Same home screen as the Sellxpert React Native app'),
  calls(
    'Call Analytics',
    'Call activity, connection rate, peak hours and associate performance',
  );

  const DashboardStyle(this.title, this.subtitle);
  final String title;
  final String subtitle;
}

/// Persisted look-and-feel choices (theme and dashboard layout).
class AppSettings {
  AppSettings._();

  static const _themeKey = 'theme_mode';
  static const _dashKey = 'dashboard_style';

  static ThemeMode theme = ThemeMode.light;
  static DashboardStyle dashboard = DashboardStyle.classic;

  /// Reads the saved choices; call once before `runApp`.
  static Future<void> load() async {
    try {
      final p = await SharedPreferences.getInstance();
      final t = p.getString(_themeKey);
      theme = ThemeMode.values.firstWhere(
        (m) => m.name == t,
        orElse: () => ThemeMode.light,
      );
      final d = p.getString(_dashKey);
      dashboard = DashboardStyle.values.firstWhere(
        (m) => m.name == d,
        orElse: () => DashboardStyle.classic,
      );
    } catch (_) {}
  }

  static Future<void> saveTheme(ThemeMode m) async {
    theme = m;
    try {
      (await SharedPreferences.getInstance()).setString(_themeKey, m.name);
    } catch (_) {}
  }

  static Future<void> saveDashboard(DashboardStyle d) async {
    dashboard = d;
    try {
      (await SharedPreferences.getInstance()).setString(_dashKey, d.name);
    } catch (_) {}
  }
}

final themeModeProvider = StateProvider<ThemeMode>((ref) => AppSettings.theme);
final dashboardStyleProvider = StateProvider<DashboardStyle>(
  (ref) => AppSettings.dashboard,
);
