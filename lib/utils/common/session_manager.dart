import 'dart:async';

/// Global session-expiry event bus.
/// ApiService emits into this; the top-level widget listens and navigates.
class SessionManager {
  SessionManager._();
  static final SessionManager instance = SessionManager._();

  final StreamController<void> _sessionExpiredController =
  StreamController<void>.broadcast();

  Stream<void> get onSessionExpired => _sessionExpiredController.stream;

  bool _isHandling = false;

  /// Called from the Dio interceptor when a 401/403/session-expired
  /// response is detected. Guarded so parallel Future.wait() calls
  /// only trigger one navigation event.
  void notifySessionExpired() {
    if (_isHandling) return;
    _isHandling = true;
    _sessionExpiredController.add(null);

    // Reset the guard after a short delay so a future real expiry
    // (after re-login) can be detected again.
    Future.delayed(const Duration(seconds: 2), () {
      _isHandling = false;
    });
  }

  void dispose() {
    _sessionExpiredController.close();
  }
}