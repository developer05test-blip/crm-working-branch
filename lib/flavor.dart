import 'package:flutter/material.dart';

/// Per-client build config, fed by `--dart-define-from-file=env/<flavor>.json`
/// (the Flutter counterpart of the RN app's `.env.<flavor>` files).
class Flavor {
  Flavor._();

  static const name = String.fromEnvironment(
    'FLAVOR',
    defaultValue: 'sellxpert',
  );
  static const appName = String.fromEnvironment(
    'APP_NAME',
    defaultValue: 'SellXpert',
  );

  /// App name split for the two-tone header: "Shubh Sankalp" -> Shubh | Sankalp, "SellXpert" -> Sell | Xpert.
  static final _split = appName.contains(' ')
      ? appName.indexOf(' ')
      : (RegExp(r'(?<=[a-z])(?=[A-Z])').firstMatch(appName)?.start ??
            appName.length);
  static final appNameHead = appName.substring(0, _split);
  static final appNameTail = appName.substring(_split);

  /// Company domain used for login (RN `USER_URL`).
  static const defaultDomain = String.fromEnvironment('DEFAULT_DOMAIN');

  /// Client flavors ship their company URL in env/FLAVOR.json and hide the field;
  /// only the generic SellXpert build leaves it empty and asks the user.
  static const hasFixedDomain = defaultDomain != '';

  /// Wide logo (splash, login) and square icon (headers).
  static const logoAsset = String.fromEnvironment(
    'LOGO_ASSET',
    defaultValue: 'assets/images/sellxpert_logo.png',
  );
  static const iconAsset = String.fromEnvironment(
    'ICON_ASSET',
    defaultValue: 'assets/images/sellxpert_icon.png',
  );

  /// Square logos (SSR) need more room than the wide SellXpert wordmark.
  static const logoIsSquare = bool.fromEnvironment('LOGO_SQUARE');

  static final primary = _color(
    const String.fromEnvironment('PRIMARY_COLOR', defaultValue: '1F86C7'),
  );
  static final secondary = _color(
    const String.fromEnvironment('SECONDARY_COLOR', defaultValue: '2A9AD9'),
  );
  static final ink = _color(
    const String.fromEnvironment('INK_COLOR', defaultValue: '1F3B5C'),
  );

  /// Royal-blue accent used on the dashboard (buttons, charts) and the dark navy of its hero cards.
  static final accent = _color(
    const String.fromEnvironment('ACCENT_COLOR', defaultValue: '2F5BFF'),
  );
  static final navy = _color(
    const String.fromEnvironment('NAVY_COLOR', defaultValue: '142B55'),
  );

  // Accepts "#RRGGBB" or "RRGGBB".
  static Color _color(String hex) =>
      Color(0xFF000000 | int.parse(hex.replaceAll('#', ''), radix: 16));
}
