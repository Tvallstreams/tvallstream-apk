import 'package:supabase_flutter/supabase_flutter.dart';

import 'device_identity.dart';
import 'subscription_draft_storage.dart';

class SubscriptionDraftService {
  const SubscriptionDraftService();

  final _storage = const SubscriptionDraftStorage();

  Future<void> save({
    int? subscriptionId,
    required String title,
    required String dnsUrl,
    required String username,
    required String password,
  }) async {
    final client = Supabase.instance.client;
    final uid = client.auth.currentUser?.id;
    final mac = await DeviceIdentity.getFixedMac();

    if (uid == null ||
        mac == null ||
        mac.trim().isEmpty ||
        client.auth.currentUser?.id != uid) {
      throw StateError('Session unavailable');
    }

    final dns = Uri.tryParse(dnsUrl.trim());

    if (title.trim().isEmpty ||
        username.trim().isEmpty ||
        password.trim().isEmpty ||
        dns == null ||
        !['http', 'https'].contains(dns.scheme) ||
        dns.host.isEmpty ||
        dns.userInfo.isNotEmpty ||
        dns.hasQuery ||
        dns.hasFragment) {
      throw const FormatException('Invalid subscription data');
    }

    final items = await _storage.read(uid: uid, mac: mac);

    if (client.auth.currentUser?.id != uid) {
      throw StateError('Session changed');
    }

    var id = subscriptionId;

    if (id == null) {
      id = -1;

      while (items.any((item) => item['id'] == id)) {
        id = id! - 1;
      }
    }

    final entry = <String, dynamic>{
      'id': id,
      'title': title.trim(),
      'dns_url': dnsUrl.trim(),
      'username': username.trim(),
      'password': password,
      'confirmed': false,
    };

    final index = items.indexWhere((item) => item['id'] == id);

    if (index >= 0) {
      items[index] = entry;
    } else {
      items.add(entry);
    }

    await _storage.save(uid: uid, mac: mac, items: items);

    if (client.auth.currentUser?.id != uid) {
      throw StateError('Session changed');
    }
  }
}
