
 // secure_session_storage.dart - BUILD 244 ANDROID

import 'package:flutter/foundation.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class SecureSessionStorage extends LocalStorage {
  static const String _sessionKey =
      'tvallstream_supabase_session';

  final FlutterSecureStorage _storage =
      const FlutterSecureStorage(
    aOptions: AndroidOptions(
      encryptedSharedPreferences: true,
    ),
  );

  void _diagnostic(String event) {
    debugPrint('[TVAllstream][SecureSession] $event');
  }

  @override
  Future<void> initialize() async {
    _diagnostic('STORAGE_INITIALIZED');
  }

  Future<String?> _readSession() async {
    try {
      final session = await _storage.read(
        key: _sessionKey,
      );

      _diagnostic(
        session == null || session.isEmpty
            ? 'SESSION_MISSING'
            : 'SESSION_FOUND',
      );

      return session;
    } catch (_) {
      _diagnostic('SESSION_READ_ERROR');
      rethrow;
    }
  }

  @override
  Future<bool> hasAccessToken() async {
    final session = await _readSession();
    return session != null && session.isNotEmpty;
  }

  @override
  Future<String?> accessToken() async {
    return _readSession();
  }

  @override
  Future<void> persistSession(
    String persistSessionString,
  ) async {
    try {
      await _storage.write(
        key: _sessionKey,
        value: persistSessionString,
      );

      _diagnostic('SESSION_SAVED');
    } catch (_) {
      _diagnostic('SESSION_WRITE_ERROR');
      rethrow;
    }
  }

  @override
  Future<void> removePersistedSession() async {
    _diagnostic('SESSION_REMOVAL_REQUESTED');

    try {
      await _storage.delete(
        key: _sessionKey,
      );

      _diagnostic('SESSION_REMOVED');
    } catch (_) {
      _diagnostic('SESSION_REMOVE_ERROR');
      rethrow;
    }
  }
}
