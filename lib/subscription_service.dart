// subscription_service.dart - BUILD 243 ANDROID
import 'package:supabase_flutter/supabase_flutter.dart';

enum SubscriptionStatus { active, expired, invalid, unlinked, unavailable }

class SubscriptionState {
  final SubscriptionStatus status;
  final String? expiry;
  final int? daysRemaining;

  const SubscriptionState(this.status, {this.expiry, this.daysRemaining});
}

class SubscriptionService {
  const SubscriptionService();

  Future<SubscriptionState> check({required String fixedMac}) async {
    const unavailable = SubscriptionState(SubscriptionStatus.unavailable);
    final client = Supabase.instance.client;
    final uid = client.auth.currentUser?.id;
    final mac = fixedMac.trim().toLowerCase();
    if (uid == null || mac.isEmpty) return unavailable;

    try {
      final result = await client.rpc('consultar_estado_subscricao')
          .timeout(const Duration(seconds: 15));
      if (client.auth.currentUser?.id != uid) return unavailable;
      if (result is! List) return unavailable;
      if (result.isEmpty) {
        return const SubscriptionState(SubscriptionStatus.unlinked);
      }
      if (result.length != 1 || result.first is! Map) return unavailable;
      final row = result.first as Map;
      if (row['mac_address']?.toString().trim().toLowerCase() != mac) {
        return const SubscriptionState(SubscriptionStatus.invalid);
      }
      final expiry = row['expire_date']?.toString();
      final days = row['dias_restantes'];
      final status = switch (row['estado']) {
        'active' => SubscriptionStatus.active,
        'expired' => SubscriptionStatus.expired,
        'invalid' => SubscriptionStatus.invalid,
        _ => SubscriptionStatus.unavailable,
      };
      if (status == SubscriptionStatus.active ||
          status == SubscriptionStatus.expired) {
        if (expiry == null || DateTime.tryParse(expiry) == null ||
            days is! int ||
            (status == SubscriptionStatus.active && days < 0) ||
            (status == SubscriptionStatus.expired && days >= 0)) {
          return unavailable;
        }
      }
      return SubscriptionState(status,
          expiry: expiry, daysRemaining: days is int ? days : null);
    } catch (_) {
      return unavailable;
    }
  }
}
