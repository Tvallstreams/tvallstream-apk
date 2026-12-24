import 'dart:convert';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

class SubscriptionDeletedStorage {
  const SubscriptionDeletedStorage();

  static const _storage = FlutterSecureStorage(
    aOptions: AndroidOptions(encryptedSharedPreferences: true),
  );

  String _key(String uid, String mac) =>
      'tvallstream_deleted_${uid}_${mac.trim().toLowerCase()}';

  Future<Map<int, String>> read({
    required String uid,
    required String mac,
  }) async {
    final value = await _storage.read(key: _key(uid, mac));

    if (value == null || value.isEmpty) {
      return <int, String>{};
    }

    final decoded = jsonDecode(value);

    // Remove os bloqueios antigos baseados apenas no ID.
    if (decoded is List) {
      return <int, String>{};
    }

    return (decoded as Map).map(
      (key, value) => MapEntry(
        int.parse(key.toString()),
        value as String,
      ),
    );
  }

  Future<void> save({
    required String uid,
    required String mac,
    required Map<int, String> revisions,
  }) async {
    await _storage.write(
      key: _key(uid, mac),
      value: jsonEncode(
        revisions.map(
          (key, value) => MapEntry(key.toString(), value),
        ),
      ),
    );
  }
}
