import 'package:flutter_secure_storage/flutter_secure_storage.dart';

class SubscriptionSelectionStorage {
  const SubscriptionSelectionStorage();

  static const _storage = FlutterSecureStorage(
    aOptions: AndroidOptions(
      encryptedSharedPreferences: true,
    ),
  );

  String _key(String uid) {
    if (uid.trim().isEmpty) {
      throw ArgumentError('Invalid user identity');
    }

    return 'tvallstream_selected_subscription_$uid';
  }

  Future<int?> read(String uid) async {
    final value = await _storage.read(
      key: _key(uid),
    );

    final id = int.tryParse(value ?? '');

    return id != null && id > 0 ? id : null;
  }

  Future<void> select({
    required String uid,
    required int subscriptionId,
  }) async {
    if (subscriptionId <= 0) {
      throw ArgumentError('Invalid subscription identity');
    }

    await _storage.write(
      key: _key(uid),
      value: subscriptionId.toString(),
    );
  }

  Future<void> selectPrimary(String uid) async {
    await _storage.delete(
      key: _key(uid),
    );
  }
}