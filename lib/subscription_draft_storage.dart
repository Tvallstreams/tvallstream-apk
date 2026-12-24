import 'dart:convert';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';

class SubscriptionDraftStorage {
  const SubscriptionDraftStorage();

  static const _storage = FlutterSecureStorage(
    aOptions: AndroidOptions(encryptedSharedPreferences: true),
  );

  String _key(String uid, String mac) {
    if (uid.trim().isEmpty || mac.trim().isEmpty) {
      throw ArgumentError('Invalid device identity');
    }

    return 'tvallstream_drafts_${uid}_${mac.trim().toLowerCase()}';
  }

  Future<List<Map<String, dynamic>>> read({
    required String uid,
    required String mac,
  }) async {
    final value = await _storage.read(key: _key(uid, mac));

    if (value == null || value.isEmpty) {
      return [];
    }

    final decoded = jsonDecode(value);

    if (decoded is! List) {
      throw const FormatException('Invalid subscription data');
    }

    return decoded
        .map((item) => Map<String, dynamic>.from(item as Map))
        .toList();
  }

  Future<void> save({
    required String uid,
    required String mac,
    required List<Map<String, dynamic>> items,
  }) async {
    await _storage.write(key: _key(uid, mac), value: jsonEncode(items));
  }

  Future<void> clear({required String uid, required String mac}) async {
    await _storage.delete(key: _key(uid, mac));
  }
}
