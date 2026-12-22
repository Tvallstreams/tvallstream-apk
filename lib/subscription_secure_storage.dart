import 'dart:convert';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';

class SubscriptionSecureStorage {
  const SubscriptionSecureStorage();

  static const _storage = FlutterSecureStorage(
    aOptions: AndroidOptions(
      encryptedSharedPreferences: true,
    ),
  );

  String _key(String uid, int subscriptionId) {
    if (uid.trim().isEmpty || subscriptionId <= 0) {
      throw ArgumentError('Invalid subscription identity');
    }

    return 'tvallstream_subscription_${uid}_$subscriptionId';
  }

  Future<void> save({
    required String uid,
    required int subscriptionId,
    required String title,
    required String dnsUrl,
    required String username,
    required String password,
    required String revision,
  }) async {
    await _storage.write(
      key: _key(uid, subscriptionId),
      value: jsonEncode({
        'title': title,
        'dns_url': dnsUrl,
        'username': username,
        'password': password,
        'revision': revision,
      }),
    );
  }

  Future<Map<String, String>?> read({
    required String uid,
    required int subscriptionId,
  }) async {
    final value = await _storage.read(
      key: _key(uid, subscriptionId),
    );

    if (value == null || value.isEmpty) {
      return null;
    }

    final data = jsonDecode(value);

    if (data is! Map<String, dynamic>) {
      throw const FormatException(
        'Invalid subscription data',
      );
    }

    return Map<String, String>.from(data);
  }

  Future<void> remove({
    required String uid,
    required int subscriptionId,
  }) async {
    await _storage.delete(
      key: _key(uid, subscriptionId),
    );
  }
}