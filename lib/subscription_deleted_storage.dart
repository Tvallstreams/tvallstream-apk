import 'dart:convert';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

class SubscriptionDeletedStorage {
  const SubscriptionDeletedStorage();

  static const _storage = FlutterSecureStorage(
    aOptions: AndroidOptions(encryptedSharedPreferences: true),
  );

  String _key(String uid, String mac) =>
      'tvallstream_deleted_${uid}_${mac.trim().toLowerCase()}';

  Future<Set<int>> read({
    required String uid,
    required String mac,
  }) async {
    final value = await _storage.read(key: _key(uid, mac));

    if (value == null || value.isEmpty) {
      return <int>{};
    }

    return (jsonDecode(value) as List).cast<int>().toSet();
  }

  Future<void> save({
    required String uid,
    required String mac,
    required Set<int> ids,
  }) async {
    await _storage.write(
      key: _key(uid, mac),
      value: jsonEncode(ids.toList()),
    );
  }
}
