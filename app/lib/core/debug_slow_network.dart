import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

/// Debug builds only: holds every Supabase request (REST, RPC, Edge
/// Functions, auth) for a while, so loading states stay on screen long
/// enough to look at. Turn it on with
///
///   flutter run ... --dart-define=DEBUG_SLOW_NETWORK_MS=2000
///
/// Ignored in release builds and when unset. Realtime is not delayed.
const _delayMs = int.fromEnvironment('DEBUG_SLOW_NETWORK_MS');

/// The client to pass to `Supabase.initialize`, or null for the default.
http.Client? debugSlowNetworkClient() {
  if (!kDebugMode || _delayMs <= 0) return null;
  debugPrint('DEBUG_SLOW_NETWORK_MS: every request waits ${_delayMs}ms');
  return _SlowClient(http.Client(), const Duration(milliseconds: _delayMs));
}

class _SlowClient extends http.BaseClient {
  _SlowClient(this._inner, this._delay);

  final http.Client _inner;
  final Duration _delay;

  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) async {
    await Future<void>.delayed(_delay);
    return _inner.send(request);
  }

  @override
  void close() => _inner.close();
}
