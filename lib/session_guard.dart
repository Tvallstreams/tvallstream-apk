
// session_guard.dart - BUILD 244 ANDROID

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

  static const String _identityKey =
      'tvallstream_authenticated_identity_v1';

  final SecureSessionStorage _storage =
      SecureSessionStorage();

  Future<SessionGuardStatus>? _pending;
Future<SessionGuardStatus> requestActivation() async {
  final pending = _pending;

  if (pending != null) {
    return pending;
  }

  final operation = _requestActivation();
  _pending = operation;

  try {
    return await operation;
  } finally {
    _pending = null;
  }
}

Future<SessionGuardStatus> _requestActivation() async {
  try {
    final status = await _verifySession();

    if (status != SessionGuardStatus.installationUnknown) {
      return status;
    }

    final prefs = await SharedPreferences.getInstance();
    await prefs.reload();

    if (prefs.getString(_identityKey) != null) {
      return SessionGuardStatus.recoveryRequired;
    }

    if (await _storage.hasAccessToken() ||
        _client.auth.currentSession != null ||
        _client.auth.currentUser != null) {
      return SessionGuardStatus.temporarilyUnavailable;
    }

    final response = await _client.auth.signInAnonymously();

    final user = response.user;
    final session = response.session;

    if (user == null ||
        session == null ||
        session.user.id != user.id ||
        _client.auth.currentUser?.id != user.id) {
      return SessionGuardStatus.temporarilyUnavailable;
    }

    final saved = await prefs.setString(
      _identityKey,
      user.id,
    );

    if (!saved) {
      return SessionGuardStatus.temporarilyUnavailable;
    }

    _diagnostic('ACTIVATION_SESSION_CREATED');

    return _verifySession();

  } catch (_) {
    _diagnostic('ACTIVATION_SESSION_ERROR');
    return SessionGuardStatus.temporarilyUnavailable;
  }
}
  SupabaseClient get _client =>
      Supabase.instance.client;

  void _diagnostic(String event) {
    debugPrint('[TVAllstream][SessionGuard] $event');
  }

  Future<SessionGuardStatus> ensureSession() async {
    final pending = _pending;

    if (pending != null) {
      return pending;
    }

    final operation = _verifySession();
    _pending = operation;

    try {
      return await operation;
    } finally {
      _pending = null;
    }
  }

  Future<SessionGuardStatus> _verifySession() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.reload();

      final previousUid = prefs.getString(_identityKey);

      // Allow the SDK time to restore its existing session.
      for (var attempt = 0; attempt < 10; attempt++) {
        final session = _client.auth.currentSession;
        final user = _client.auth.currentUser;

        if (session != null && user != null) {
          if (session.user.id != user.id ||
              (previousUid != null &&
                  previousUid != user.id)) {
            _diagnostic('IDENTITY_MISMATCH');
            return SessionGuardStatus.identityMismatch;
          }

          if (session.isExpired) {
            await Future<void>.delayed(
              const Duration(seconds: 1),
            );
            continue;
          }

          if (previousUid == null) {
            final saved = await prefs.setString(
              _identityKey,
              user.id,
            );

            if (!saved) {
              _diagnostic('IDENTITY_MARKER_WRITE_ERROR');
              return SessionGuardStatus.temporarilyUnavailable;
            }
          }

          if (_client.auth.currentUser?.id != user.id ||
              _client.auth.currentSession == null) {
            return SessionGuardStatus.temporarilyUnavailable;
          }

          _diagnostic('IDENTITY_PRESERVED');
          return SessionGuardStatus.ready;
        }

        await Future<void>.delayed(
          const Duration(seconds: 1),
        );
      }

      // Never treat a storage error as a new installation.
      final storedSession = await _storage.hasAccessToken();

      if (storedSession ||
          _client.auth.currentSession != null) {
        _diagnostic('SESSION_RECOVERY_PENDING');
        return SessionGuardStatus.temporarilyUnavailable;
      }

      if (previousUid != null) {
        _diagnostic('RECOVERY_REQUIRED');
        return SessionGuardStatus.recoveryRequired;
      }

      // Older installations may not have the marker yet.
      // Missing marker alone does not prove a fresh install.
      _diagnostic('INSTALLATION_UNKNOWN');
      return SessionGuardStatus.installationUnknown;

    } catch (_) {
      _diagnostic('SESSION_VERIFICATION_ERROR');
      return SessionGuardStatus.temporarilyUnavailable;
    }
  }
}
