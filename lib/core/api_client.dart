import 'dart:io';

import 'package:dio/dio.dart';
import 'package:dio/io.dart';

import 'app_log.dart';
import 'session.dart';

class SessionExpired implements Exception {}

/// The server refused the request and said why (e.g. "Permission denied for View Data").
class ApiMessage implements Exception {
  ApiMessage(this.message);
  final String message;
  @override
  String toString() => message;
}

/// A user-friendly message for any network failure (timeout, no internet, server error).
String networkMessage(Object e) {
  final reason = serverReason(e);
  if (reason != null) return reason;
  if (e is DioException) {
    switch (e.type) {
      case DioExceptionType.connectionTimeout:
      case DioExceptionType.sendTimeout:
      case DioExceptionType.receiveTimeout:
        return 'Slow internet connection. Please check your network and try again.';
      case DioExceptionType.connectionError:
        return 'No internet connection. Please check your network and try again.';
      case DioExceptionType.badResponse:
        return 'Server error (${e.response?.statusCode ?? ''}). Please try again.';
      default:
        break;
    }
  }
  if (e is SocketException) {
    return 'No internet connection. Please check your network and try again.';
  }
  return 'Something went wrong. Please try again.';
}

/// A short reason to show the user for a failed request, or null when there is none.
String? serverReason(Object e) {
  if (e is ApiMessage) return e.message;
  if (e is DioException) {
    final d = e.response?.data;
    if (d is Map) {
      final m = '${d['RespMsg'] ?? d['Message'] ?? ''}'.trim();
      if (m.isNotEmpty) return m;
    }
  }
  return null;
}

// Talks to the SellXpert backend the same way the RN app does:
// `base_url` for the classic endpoints, `base_url_ios` for the paged list endpoints.
class ApiClient {
  ApiClient(this.session) : _dio = _newDio();

  static Dio _newDio() {
    final dio = Dio(
      BaseOptions(
        // Without timeouts a connection left stale overnight hangs forever and the
        // dashboard loader never ends until the user logs out and in again.
        connectTimeout: const Duration(seconds: 5),
        sendTimeout: const Duration(seconds: 5),
        receiveTimeout: const Duration(seconds: 5),
      ),
    );
    // Android kills idle sockets while the app is in the background. A short idle timeout
    // stops the pool from reusing a dead socket when the app comes back.
    dio.httpClientAdapter = IOHttpClientAdapter(
      createHttpClient: () =>
          HttpClient()..idleTimeout = const Duration(seconds: 5),
    );
    dio.interceptors.add(LogInterceptor2());
    return dio;
  }

  final Session session;
  Dio _dio;

  /// Drops every pooled connection (called when the app returns from the background).
  /// Requests still waiting on a dead socket fail at once and `_retry` resends them on a
  /// fresh connection.
  void resetConnections() {
    final old = _dio;
    _dio = _newDio();
    old.close(force: true);
    AppLog.add('Connections reset');
  }

  Options get _options => Options(
    headers: {
      'Authorization': 'Bearer ${session.bearerToken}',
      'User-Token': session.userToken,
      'Company-Id': session.companyId,
      'X-Request-Origin': '1',
      'Content-Type': 'application/json',
      'Accept': 'application/json',
    },
  );

  /// Retries once on a timeout / dropped connection (stale socket after the app sat idle).
  /// A request that timed out while sending / waiting for the reply may already have been
  /// processed, so only reads ([safe]) are resent then; a write is resent only when the
  /// connection itself could not be made.
  Future<Response<T>> _retry<T>(
    Future<Response<T>> Function() send, {
    bool safe = true,
  }) async {
    try {
      return await send();
    } on DioException catch (e) {
      final transient =
          e.type == DioExceptionType.connectionTimeout ||
          e.type == DioExceptionType.connectionError ||
          (safe &&
              (e.type == DioExceptionType.sendTimeout ||
                  e.type == DioExceptionType.receiveTimeout ||
                  (e.type == DioExceptionType.unknown && e.response == null)));
      if (!transient) rethrow;
      AppLog.add('Retrying after ${e.type}: ${e.requestOptions.path}');
      return await send();
    }
  }

  Future<Map<String, dynamic>> post(
    String path,
    Object? body, {
    bool ios = false,
    // Writes (e.g. saving a follow-up) must not be resent blindly: the first request may
    // already have reached the server, so a retry could create a duplicate.
    bool retry = true,
    // Hard cap on the whole call, so a loader never spins longer than this.
    Duration? timeout = const Duration(seconds: 12),
  }) async {
    final base = ios ? session.baseUrlIos : session.baseUrl;
    Future<Response<dynamic>> send() =>
        _dio.post(base + path, data: body, options: _options);
    // Listing endpoints are POSTs too: they are resent in full after a timeout, writes are not.
    final safe = RegExp(r'get|list|detail|search', caseSensitive: false).hasMatch(path);
    Future<Response<dynamic>> call() =>
        retry ? _retry(send, safe: safe) : send();
    final res = timeout == null
        ? await call()
        : await call().timeout(
            timeout,
            onTimeout: () => throw DioException(
              requestOptions: RequestOptions(path: path),
              type: DioExceptionType.receiveTimeout,
            ),
          );
    return _check(res.data);
  }

  // Form-encoded POST (the reset-password endpoint only reads form bodies).
  Future<Map<String, dynamic>> postForm(
    String path,
    Map<String, dynamic> body,
  ) async {
    final res = await _dio.post(
      session.baseUrl + path,
      data: body,
      options: Options(
        contentType: Headers.formUrlEncodedContentType,
        headers: {
          'User-Token': session.userToken,
          'Company-Id': session.companyId,
          'X-Request-Origin': '1',
        },
      ),
    );
    return _check(res.data);
  }

  Future<Map<String, dynamic>> get(String path, {bool ios = false}) async {
    final base = ios ? session.baseUrlIos : session.baseUrl;
    final res = await _retry(
      () => _dio.get(base + path, options: _options),
    ).timeout(
      const Duration(seconds: 12),
      onTimeout: () => throw DioException(
        requestOptions: RequestOptions(path: path),
        type: DioExceptionType.receiveTimeout,
      ),
    );
    return _check(res.data);
  }

  /// Multipart upload (RN posts the picked file as the `file` field). The JSON
  /// content type must not be sent here, or the server can't read the form data.
  Future<Map<String, dynamic>> upload(String path, String filePath) async {
    final name = filePath.split('/').last;
    final ext = name.contains('.') ? name.split('.').last.toLowerCase() : '';
    // Without a content type the server sees every file as application/octet-stream.
    const types = {
      'pdf': 'application/pdf',
      'jpg': 'image/jpeg',
      'jpeg': 'image/jpeg',
      'png': 'image/png',
    };
    final form = FormData.fromMap({
      'file': await MultipartFile.fromFile(
        filePath,
        filename: name,
        contentType: types[ext] == null
            ? null
            : DioMediaType.parse(types[ext]!),
      ),
    });
    final res = await _dio.post(
      session.baseUrl + path,
      data: form,
      options: Options(
        // A large PDF or photo on a slow network needs more than the default 30 s.
        sendTimeout: const Duration(minutes: 3),
        receiveTimeout: const Duration(minutes: 2),
        headers: {
          'Authorization': 'Bearer ${session.bearerToken}',
          'User-Token': session.userToken,
          'Company-Id': session.companyId,
          'X-Request-Origin': '1',
          'Accept': 'application/json',
        },
      ),
    );
    return _check(res.data);
  }

  /// Plain GET to an absolute URL (used for the public states list).
  Future<Map<String, dynamic>> getUrl(String url) async {
    final res = await _dio.get(url);
    return Map<String, dynamic>.from(res.data as Map);
  }

  Map<String, dynamic> _check(dynamic data) {
    final json = Map<String, dynamic>.from(data as Map);
    if (json['StatusCode'] == 401 || json['RespCode'] == 401) {
      final msg = '${json['Message'] ?? json['RespMsg'] ?? ''}'.trim();
      AppLog.add('401 in body: $msg');
      // A refusal for this user is not an expired session.
      if (msg.toLowerCase().contains('permission')) throw ApiMessage(msg);
      throw SessionExpired();
    }
    return json;
  }
}
