// session_guard.dart - BUILD 251 ANDROID
// ACTIVATION FIX

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'secure_session_storage.dart';

enum SessionGuardStatus {
  ready,
  recoveryRequired,
  installationUnknown,
  temporarilyUnavailable,
  identityMismatch,
}

class SessionGuard {
  SessionGuard._();

  static final SessionGuard instance = SessionGuard._();

  static const String _legacyIdentityKey =
      'tvallstream_authenticated_identity_v1';

  final SecureSessionStorage _storage =
      SecureSessionStorage();

  SupabaseClient get _client =>
      Supabase.instance.client;

  Future<SessionGuardStatus>? _pending;

  void _diagnostic(String event) {
    debugPrint('[TVAllstream][SessionGuard] $event');
  }

  Future<SessionGuardStatus> ensureSession() {
    return _run(allowActivation: false);
  }

  Future<SessionGuardStatus> requestActivation() {
    return _run(allowActivation: true);
  }

  Future<SessionGuardStatus> _run({
    required bool allowActivation,
  }) async {
    final pending = _pending;

    if (pending != null) {
      return pending;
    }

    final operation = _verifySession(
      allowActivation: allowActivation,
    );

    _pending = operation;

    try {
      return await operation;
    } finally {
      _pending = null;
    }
  }

  bool _isDefinitiveAuthError(AuthException error) {
    final code = error.code;

    return code == 'user_not_found' ||
        code == 'session_not_found' ||
        code == 'refresh_token_not_found';
  }

  Future<bool> _clearRevokedSession() async {
    try {
      await _client.auth.signOut(
        scope: SignOutScope.local,
      );

      if (_client.auth.currentSession != null ||
          _client.auth.currentUser != null) {
        return false;
      }

      await _storage.removePersistedSession();

      final prefs =
          await SharedPreferences.getInstance();

      await prefs.remove(_legacyIdentityKey);

      _diagnostic('REVOKED_SESSION_REMOVED');

      return true;
    } catch (_) {
      _diagnostic('SESSION_REMOVAL_ERROR');
      return false;
    }
  }

  Future<SessionGuardStatus> _createSession() async {
    try {
      if (_client.auth.currentSession != null ||
          _client.auth.currentUser != null ||
          await _storage.hasAccessToken()) {
        return SessionGuardStatus.temporarilyUnavailable;
      }

      final response =
          await _client.auth.signInAnonymously();

      final user = response.user;
      final session = response.session;

      if (user == null ||
          session == null ||
          session.user.id != user.id ||
          _client.auth.currentUser?.id != user.id) {
        return SessionGuardStatus.temporarilyUnavailable;
      }

      final prefs =
          await SharedPreferences.getInstance();

      await prefs.remove(_legacyIdentityKey);

      _diagnostic('NEW_ACTIVATION_SESSION_CREATED');

      return SessionGuardStatus.ready;
    } catch (_) {
      _diagnostic('ACTIVATION_SESSION_ERROR');
      return SessionGuardStatus.temporarilyUnavailable;
    }
  }

  Future<SessionGuardStatus> _verifySession({
    required bool allowActivation,
  }) async {
    try {
      for (var attempt = 0; attempt < 10; attempt++) {
        final session = _client.auth.currentSession;
        final user = _client.auth.currentUser;

        if (session != null && user != null) {
          if (session.user.id != user.id) {
            _diagnostic('IDENTITY_MISMATCH');
            return SessionGuardStatus.identityMismatch;
          }

          break;
        }

        await Future<void>.delayed(
          const Duration(seconds: 1),
        );
      }

      final session = _client.auth.currentSession;
      final user = _client.auth.currentUser;

      if (session != null && user != null) {
        final uid = user.id;

        try {
          if (session.isExpired) {
            await _client.auth.refreshSession()
                .timeout(const Duration(seconds: 15));
          }

          if (_client.auth.currentUser?.id != uid ||
              _client.auth.currentSession == null) {
            return SessionGuardStatus.temporarilyUnavailable;
          }

          final exists = await _client.rpc(
            'verificar_identidade_auth',
          ).timeout(const Duration(seconds: 15));

          if (_client.auth.currentUser?.id != uid) {
            return SessionGuardStatus.temporarilyUnavailable;
          }

          if (exists == true) {
            final prefs =
                await SharedPreferences.getInstance();

            await prefs.remove(_legacyIdentityKey);

            _diagnostic('VALID_IDENTITY_PRESERVED');

            return SessionGuardStatus.ready;
          }

          if (exists != false) {
            return SessionGuardStatus.temporarilyUnavailable;
          }

          _diagnostic('AUTH_IDENTITY_DELETED');

        } on AuthException catch (error) {
          if (!_isDefinitiveAuthError(error)) {
            _diagnostic('AUTH_TEMPORARILY_UNAVAILABLE');

            return SessionGuardStatus.temporarilyUnavailable;
          }

          final currentUid =
              _client.auth.currentUser?.id;

          if (currentUid != null && currentUid != uid) {
            return SessionGuardStatus.identityMismatch;
          }

          _diagnostic('AUTH_SESSION_REVOKED');
        }

        if (!allowActivation) {
          return SessionGuardStatus.recoveryRequired;
        }

        final cleared = await _clearRevokedSession();

        if (!cleared) {
          return SessionGuardStatus.temporarilyUnavailable;
        }

        return _createSession();
      }

      if (await _storage.hasAccessToken() ||
          _client.auth.currentSession != null ||
          _client.auth.currentUser != null) {
        _diagnostic('SESSION_RECOVERY_PENDING');

        return SessionGuardStatus.temporarilyUnavailable;
      }

      if (!allowActivation) {
        return SessionGuardStatus.installationUnknown;
      }

      return _createSession();

    } catch (_) {
      _diagnostic('SESSION_VERIFICATION_ERROR');

      return SessionGuardStatus.temporarilyUnavailable;
    }
  }
}
