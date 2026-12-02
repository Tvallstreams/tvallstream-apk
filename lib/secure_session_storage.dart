
// secure_session_storage.dart - BUILD 226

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

  @override
  Future<void> initialize() async {}

  @override
  Future<bool> hasAccessToken() async {
    final session = await _storage.read(
      key: _sessionKey,
    );

    return session != null && session.isNotEmpty;
  }

  @override
  Future<String?> accessToken() async {
    return _storage.read(
      key: _sessionKey,
    );
  }

  @override
  Future<void> persistSession(
    String persistSessionString,
  ) async {
    await _storage.write(
      key: _sessionKey,
      value: persistSessionString,
    );
  }

  @override
  Future<void> removePersistedSession() async {
    await _storage.delete(
      key: _sessionKey,
    );
  }
}
