import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

/// Logged-in user data persisted on device. Mirrors the AsyncStorage keys of the RN app.
class Session {
  Session({
    required this.baseUrl,
    required this.baseUrlIos,
    required this.userToken,
    required this.bearerToken,
    required this.userId,
    required this.companyId,
    required this.userName,
    this.orgId = '',
    this.cityId = '',
    this.branchId = '',
    this.domainUrl = '',
    this.isGuest = false,
    this.chargesFlag = '',
  });

  final String baseUrl;
  final String baseUrlIos;
  final String userToken;
  final String bearerToken;
  final String userId;
  final String companyId;
  final String userName;

  /// Identifiers the notification service needs (from the login response).
  final String orgId;
  final String cityId;
  final String branchId;

  /// Company web URL (verify-domain `domain_url`); the team tree page lives here.
  final String domainUrl;

  /// Guest login: browse projects and inventory only (no personal data).
  final bool isGuest;

  /// `UserDetail.charges_flag` from login; 1 enables the EMI reports (as in RN).
  final String chargesFlag;

  static const _key = 'session';

  static Future<Session?> load() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_key);
    if (raw == null) return null;
    try {
      final m = jsonDecode(raw) as Map<String, dynamic>;
      return Session(
        baseUrl: m['baseUrl'],
        baseUrlIos: m['baseUrlIos'],
        userToken: m['userToken'],
        bearerToken: m['bearerToken'],
        userId: m['userId'],
        companyId: m['companyId'],
        userName: m['userName'] ?? '',
        orgId: m['orgId'] ?? '',
        cityId: m['cityId'] ?? '',
        branchId: m['branchId'] ?? '',
        domainUrl: m['domainUrl'] ?? '',
        isGuest: m['isGuest'] == true,
        chargesFlag: m['chargesFlag'] ?? '',
      );
    } catch (_) {
      return null;
    }
  }

  Future<void> save() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
      _key,
      jsonEncode({
        'baseUrl': baseUrl,
        'baseUrlIos': baseUrlIos,
        'userToken': userToken,
        'bearerToken': bearerToken,
        'userId': userId,
        'companyId': companyId,
        'userName': userName,
        'orgId': orgId,
        'cityId': cityId,
        'branchId': branchId,
        'domainUrl': domainUrl,
        'isGuest': isGuest,
        'chargesFlag': chargesFlag,
      }),
    );
  }

  static Future<void> clear() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_key);
  }
}
