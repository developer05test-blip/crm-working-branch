import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/legacy.dart';

import 'api_client.dart';
import 'session.dart';

/// Current login session; null when logged out.
final sessionProvider = StateProvider<Session?>((ref) => null);

final apiProvider = Provider<ApiClient>((ref) {
  final session = ref.watch(sessionProvider);
  if (session == null) throw StateError('Not logged in');
  return ApiClient(session);
});
