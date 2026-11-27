import 'dart:convert';

import 'package:flutter/widgets.dart';
import 'package:go_router/go_router.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:url_launcher/url_launcher.dart';

/// Remembers the add-follow-up page while it is open, so that if Android kills the app
/// while the user is in the dialer, the next launch reopens that page instead of home.
const _key = 'last_add_followup';

/// Pushes the add-follow-up page, persisting its arguments until it is closed.
Future<T?> openAddFollowup<T>(
  BuildContext context,
  Map<String, dynamic> extra,
) => openAddFollowupOn<T>(GoRouter.of(context), extra);

Future<T?> openAddFollowupOn<T>(
  GoRouter router,
  Map<String, dynamic> extra,
) async {
  final prefs = await SharedPreferences.getInstance();
  await prefs.setString(_key, jsonEncode(extra));
  final result = await router.push<T>('/add-followup', extra: extra);
  await prefs.remove(_key);
  return result;
}

/// Arguments of the add-follow-up page that was open when the app last died, if any.
Future<Map<String, dynamic>?> takeLastAddFollowup() async {
  final prefs = await SharedPreferences.getInstance();
  final raw = prefs.getString(_key);
  if (raw == null) return null;
  try {
    return Map<String, dynamic>.from(jsonDecode(raw) as Map);
  } catch (_) {
    await prefs.remove(_key);
    return null;
  }
}

Future<void> clearLastAddFollowup() async =>
    (await SharedPreferences.getInstance()).remove(_key);

Map<String, dynamic>? _pendingCall;
bool _away = false;

/// Dials [phone]; when the user comes back to the app, the add-follow-up page for
/// [followup] opens by itself (see [CallFollowupObserver]). The arguments are also saved
/// so the page still opens if Android killed the app during the call.
Future<void> callThenFollowup(
  String phone,
  Map<String, dynamic>? followup,
) async {
  if (followup != null) {
    _pendingCall = followup;
    _away = false;
    (await SharedPreferences.getInstance()).setString(
      _key,
      jsonEncode(followup),
    );
  }
  final ok = await launchUrl(Uri(scheme: 'tel', path: phone));
  if (!ok) {
    _pendingCall = null;
    await clearLastAddFollowup();
  }
}

/// Opens the pending add-follow-up page once the app resumes after a call.
class CallFollowupObserver with WidgetsBindingObserver {
  CallFollowupObserver(this.router);

  final GoRouter router;

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (_pendingCall == null) return;
    if (state == AppLifecycleState.paused) {
      _away = true;
    } else if (state == AppLifecycleState.resumed && _away) {
      final extra = _pendingCall!;
      _pendingCall = null;
      _away = false;
      openAddFollowupOn(router, extra);
    }
  }
}
