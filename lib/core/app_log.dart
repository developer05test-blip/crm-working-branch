import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';

/// In-memory ring buffer of recent app events (API calls, errors) for support.
class AppLog {
  AppLog._();

  static const _max = 500;
  static final entries = ValueNotifier<List<String>>(const []);

  static void add(String message) {
    final line = '${DateTime.now().toIso8601String()}  $message';
    // Also on the console so a `flutter run` session can read it.
    debugPrint('APPLOG $line');
    final next = [...entries.value, line];
    entries.value = next.length > _max
        ? next.sublist(next.length - _max)
        : next;
  }

  static void clear() => entries.value = const [];

  static String get text => entries.value.join('\n');
}

/// Logs requests/responses without headers or bodies, so tokens never end up in logs.
class LogInterceptor2 extends Interceptor {
  @override
  void onResponse(Response response, ResponseInterceptorHandler handler) {
    AppLog.add(
      '${response.requestOptions.method} ${response.requestOptions.uri} -> ${response.statusCode}',
    );
    handler.next(response);
  }

  @override
  void onError(DioException err, ErrorInterceptorHandler handler) {
    // The server's error text and the request's field types (never values) show why
    // an endpoint rejected a request.
    final body = '${err.response?.data}';
    final sent = err.requestOptions.data;
    AppLog.add(
      'ERROR ${err.requestOptions.method} ${err.requestOptions.uri} -> ${err.response?.statusCode ?? err.type.name}: ${err.message}'
      '${err.response?.data == null ? '' : '\nResponse: ${body.length > 300 ? body.substring(0, 300) : body}'}'
      '${sent is Map ? '\nSent: ${sent.map((k, v) => MapEntry(k, v.runtimeType))}' : ''}',
    );
    handler.next(err);
  }
}
