import 'package:supabase_flutter/supabase_flutter.dart';

import 'active_subscription.dart';
import 'active_subscription_service.dart';

class SubscriptionSyncResult {
  final ActiveSubscriptionStatus status;
  final ActiveSubscription? subscription;
  final String? title;

  const SubscriptionSyncResult(
    this.status, {
    this.subscription,
    this.title,
  });
}

class SubscriptionSyncService {
  const SubscriptionSyncService();

  Future<SubscriptionSyncResult> fetch({
    required String uid,
    required String mac,
    required int subscriptionId,
  }) async {
    const unavailable = SubscriptionSyncResult(
      ActiveSubscriptionStatus.unavailable,
    );

    const invalid = SubscriptionSyncResult(
      ActiveSubscriptionStatus.invalid,
    );

    final client = Supabase.instance.client;

    if (uid.isEmpty ||
        mac.isEmpty ||
        subscriptionId <= 0 ||
        client.auth.currentUser?.id != uid) {
      return invalid;
    }

    try {
      final response = await client.rpc(
        'app_obter_subscricao_atualizada',
        params: {
          'p_subscricao_id': subscriptionId,
        },
      ).timeout(const Duration(seconds: 20));

      if (client.auth.currentUser?.id != uid) {
        return invalid;
      }

      if (response is! List) {
        return unavailable;
      }

      if (response.isEmpty) {
        final state = await client.rpc(
          'app_estado_subscricao_adicional',
          params: {
            'p_subscricao_id': subscriptionId,
          },
        ).timeout(const Duration(seconds: 15));

        if (client.auth.currentUser?.id != uid) {
          return invalid;
        }

        switch (state) {
          case 'expired':
            return const SubscriptionSyncResult(
              ActiveSubscriptionStatus.expired,
            );

          case 'invalid':
            return invalid;

          case 'active':
            // The subscription may have changed between requests.
            return unavailable;

          default:
            return unavailable;
        }
      }

      if (response.length != 1 ||
          response.single is! Map) {
        return unavailable;
      }

      final row = Map<String, dynamic>.from(
        response.single as Map,
      );

      final id = row['id'];
      final title = row['title'];
      final dns = row['dns_url'];
      final username = row['username'];
      final password = row['password'];
      final expiry = row['expire_date'];
      final revision = row['credential_revision'];

      if (id != subscriptionId ||
          title is! String ||
          dns is! String ||
          username is! String ||
          password is! String ||
          expiry is! String ||
          revision is! String ||
          title.trim().isEmpty ||
          username.trim().isEmpty ||
          password.isEmpty ||
          revision.isEmpty) {
        return unavailable;
      }

      final uri = Uri.tryParse(dns);

      if (uri == null ||
          !['http', 'https'].contains(uri.scheme) ||
          uri.host.isEmpty ||
          uri.userInfo.isNotEmpty ||
          uri.hasQuery ||
          uri.hasFragment) {
        return invalid;
      }

      final subscription = ActiveSubscription(
        uid: uid,
        mac: mac,
        subscriptionId: subscriptionId,
        dnsUrl: dns,
        username: username,
        password: password,
        expireDate: expiry,
        revision: revision,
      );

      if (!subscription.dateValid) {
        return const SubscriptionSyncResult(
          ActiveSubscriptionStatus.expired,
        );
      }

      return SubscriptionSyncResult(
        ActiveSubscriptionStatus.active,
        subscription: subscription,
        title: title,
      );
    } catch (_) {
      return unavailable;
    }
  }
}