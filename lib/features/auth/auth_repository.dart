import 'package:dio/dio.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../core/session.dart';

// Same domain-verification token the RN app sends with `verify-domain`.
const _verifyDomainAuth =
    'eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9.eyJ2YWxpZCI6IjMiLCJjb21wYW55X2lkIjoiMSIsImNyZWF0ZWRfZGF0ZSI6IjI4LU1hci0yMDIyIDEyOjAwOjAwIEFNIiwiaWQiOiIxIiwiZnVsbF9uYW1lIjoiYWRtaW4iLCJyb2xlX2lkIjoiMSIsInBob25lMSI6Ijk5MjYwNzgzOTQiLCJwaG9uZTIiOiI5OTI2MDc4Mzk0IiwibXlzcG9uc29yX2lkIjoiMTIzNDU2Iiwic3BvbnNvcl9ieSI6IjEyMzQ1NiIsImVtYWlsX2lkIjoiYWRtaW5AZ21haWwuY29tIiwibmJmIjoxNjQ4NDc3MTE5LCJleHAiOjE2NDg0ODc5MTksImlhdCI6MTY0ODQ3NzExOX0.ky21JDXKRN84vIBs9JXsCsGJl4UHh4dL97W5Jpfc8Wg';

class LoginException implements Exception {
  LoginException(this.message);
  final String message;
  @override
  String toString() => message;
}

class AuthRepository {
  final _dio = Dio();
  static const _domainKey = 'company_domain';
  static const _emailKey = 'remember_email';
  static const _rememberKey = 'remember_me';
  static const _passwordKey = 'remember_password';
  static const _secure = FlutterSecureStorage();

  /// Saved login form values; the password is kept in the platform keystore.
  Future<({String domain, String email, String password, bool remember})>
  savedForm() async {
    final p = await SharedPreferences.getInstance();
    final remember = p.getBool(_rememberKey) ?? true;
    var password = '';
    if (remember) {
      try {
        password = await _secure.read(key: _passwordKey) ?? '';
      } catch (_) {}
    }
    return (
      password: password,
      domain: p.getString(_domainKey) ?? '',
      email: p.getString(_emailKey) ?? '',
      remember: remember,
    );
  }

  /// Resolves the company's API base URL, then logs in. Returns the saved session.
  Future<Session> login(
    String domain,
    String email,
    String password, {
    bool remember = true,
  }) async {
    final verify = await _dio.post(
      'https://sellxperts.com/api/verify-domain',
      queryParameters: {'url': domain, 'Authorization': _verifyDomainAuth},
    );
    final vJson = Map<String, dynamic>.from(verify.data as Map);
    final result = vJson['Result'];
    if (result == null || result['valid_url'] == null) {
      throw LoginException(vJson['Message']?.toString() ?? 'Invalid domain');
    }
    final baseUrl = result['valid_url'] as String;
    final baseUrlIos = (result['valid_url_ios'] ?? baseUrl) as String;

    final res = await _dio.post(
      '${baseUrl}api/login-new',
      data: {
        'email_id': email,
        'user_password': password,
        'device_modal': 'flutter',
        'device_level': '',
        'device_version': '',
        'operating_system': 'android',
      },
      options: Options(headers: {'Content-Type': 'application/json'}),
    );
    final json = Map<String, dynamic>.from(res.data as Map);
    if (json['StatusCode'] != 200) {
      throw LoginException(json['Message']?.toString() ?? 'Login failed');
    }
    final r = json['Result'] as Map;
    final user = r['UserDetail'] as Map;
    final session = Session(
      baseUrl: baseUrl,
      baseUrlIos: baseUrlIos,
      userToken: r['UserToken'].toString(),
      bearerToken: (r['AccessToken']?['token'] ?? '').toString(),
      userId: user['id'].toString(),
      companyId: user['company_id'].toString(),
      userName: (user['full_name'] ?? '').toString(),
      orgId: (r['Notification']?['OrgID'] ?? '').toString(),
      cityId: (r['Notification']?['CityID'] ?? '').toString(),
      branchId: (r['Notification']?['BranchID'] ?? '').toString(),
      domainUrl: (result['domain_url'] ?? '').toString(),
      chargesFlag: (user['charges_flag'] ?? '').toString(),
    );
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_rememberKey, remember);
    await prefs.setString(_domainKey, domain);
    if (remember) {
      // Keeps the user signed in across app restarts and prefills the form.
      await session.save();
      await prefs.setString(_emailKey, email);
      try {
        await _secure.write(key: _passwordKey, value: password);
      } catch (_) {}
    } else {
      try {
        await _secure.delete(key: _passwordKey);
      } catch (_) {}
      await Session.clear();
      await prefs.remove(_emailKey);
    }
    return session;
  }

  /// Guest login, as in RN: the company exposes a read-only guest account whose
  /// credentials come from `api/associate/guest/GetCredential`.
  Future<Session> guestLogin(String domain) async {
    final verify = await _dio.post(
      'https://sellxperts.com/api/verify-domain',
      queryParameters: {'url': domain, 'Authorization': _verifyDomainAuth},
    );
    final vJson = Map<String, dynamic>.from(verify.data as Map);
    final result = vJson['Result'];
    if (result == null || result['valid_url'] == null) {
      throw LoginException(vJson['Message']?.toString() ?? 'Invalid domain');
    }
    final baseUrl = result['valid_url'] as String;
    final baseUrlIos = (result['valid_url_ios'] ?? baseUrl) as String;

    final cred = await _dio.get(
      '${baseUrlIos}api/associate/guest/GetCredential',
    );
    final cJson = Map<String, dynamic>.from(cred.data as Map);
    final c = cJson['Result'];
    if (c is! Map || c['string1'] == null) {
      throw LoginException('Guest login is not available for this company.');
    }
    final res = await _dio.post(
      '${baseUrlIos}api/associate/guest/login',
      data: {
        'email_id': c['string1'],
        'user_password': c['string2'],
        'login_from': '2',
        'operating_system': 'linux',
      },
      options: Options(headers: {'Content-Type': 'application/json'}),
    );
    final json = Map<String, dynamic>.from(res.data as Map);
    if (json['StatusCode'] != 200) {
      throw LoginException(json['Message']?.toString() ?? 'Guest login failed');
    }
    final r = json['Result'] as Map;
    final user = (r['UserDetail'] as Map?) ?? {};
    final token = r['UserToken'].toString();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_domainKey, domain);
    // A guest session is never kept across restarts.
    await Session.clear();
    return Session(
      baseUrl: baseUrl,
      baseUrlIos: baseUrlIos,
      userToken: token,
      bearerToken: token,
      userId: (user['id'] ?? '0').toString(),
      companyId: (user['company_id'] ?? '').toString(),
      userName: (user['full_name'] ?? 'Guest').toString(),
      domainUrl: (result['domain_url'] ?? '').toString(),
      isGuest: true,
    );
  }

  /// Resolves the company's API base URL from its domain.
  Future<String> _baseUrl(String domain) async {
    final verify = await _dio.post(
      'https://sellxperts.com/api/verify-domain',
      queryParameters: {'url': domain, 'Authorization': _verifyDomainAuth},
    );
    final vJson = Map<String, dynamic>.from(verify.data as Map);
    final result = vJson['Result'];
    if (result == null || result['valid_url'] == null) {
      throw LoginException(vJson['Message']?.toString() ?? 'Invalid domain');
    }
    return result['valid_url'] as String;
  }

  Future<Map<String, dynamic>> _post(
    String url,
    Map<String, dynamic> body, {
    bool form = false,
  }) async {
    final res = await _dio.post(
      url,
      data: body,
      options: Options(
        headers: {'X-Request-Origin': '1'},
        contentType: form
            ? Headers.formUrlEncodedContentType
            : Headers.jsonContentType,
      ),
    );
    final json = Map<String, dynamic>.from(res.data as Map);
    if (json['StatusCode'] != 200) {
      throw LoginException(json['Message']?.toString() ?? 'Request failed');
    }
    return json;
  }

  /// Sends the reset OTP. Returns what the later steps need.
  Future<({String baseUrl, String sponsorId, String userId, String email})>
  sendResetOtp(String domain, String email) async {
    final baseUrl = await _baseUrl(domain);
    final json = await _post('${baseUrl}api/v1/SendOtpMobile', {
      'email_id': email,
    });
    final r = Map<String, dynamic>.from(json['Result'] as Map);
    return (
      baseUrl: baseUrl,
      sponsorId: (r['mysponsor_id'] ?? '').toString(),
      userId: (r['id'] ?? '').toString(),
      email: (r['email_id'] ?? email).toString(),
    );
  }

  Future<void> verifyResetOtp(
    String baseUrl,
    String sponsorId,
    String otp,
  ) async {
    await _post('${baseUrl}api/v1/MatchOtpMobile', {
      'mysponsor_id': sponsorId,
      'otp_sent': otp,
    });
  }

  Future<String> resetPassword(
    String baseUrl, {
    required String email,
    required String userId,
    required String password,
  }) async {
    final json = await _post('${baseUrl}api/reset-password/mobile', {
      'email_id': email,
      'password': password,
      'user_id': userId,
      'value': 1,
    }, form: true);
    return json['Message']?.toString() ?? 'Password updated';
  }
}
