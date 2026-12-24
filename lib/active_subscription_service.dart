import 'package:supabase_flutter/supabase_flutter.dart';

import 'active_subscription.dart';
import 'additional_subscription_service.dart';

enum ActiveSubscriptionStatus {
  active,
  expired,
  invalid,
  unavailable,
}

class ActiveSubscriptionService {
  const ActiveSubscriptionService();

  Future<ActiveSubscriptionStatus> check(
    ActiveSubscription subscription,
  ) async {
    final client = Supabase.instance.client;
    final uid = client.auth.currentUser?.id;

    if (uid == null || uid != subscription.uid) {
      return ActiveSubscriptionStatus.invalid;
    }

    if (!subscription.dateValid) {
      return ActiveSubscriptionStatus.expired;
    }

    if (subscription.isPrimary) {
      // Primary subscriptions retain their existing validation.
      return ActiveSubscriptionStatus.unavailable;
    }

    final id = subscription.subscriptionId;
    final revision = subscription.revision;

    if (id == null ||
        id <= 0 ||
        revision == null ||
        revision.isEmpty) {
      return ActiveSubscriptionStatus.invalid;
    }

    try {
      final result =
          await const AdditionalSubscriptionService()
              .checkRevision(
        id: id,
        revision: revision,
      );

      if (client.auth.currentUser?.id != uid) {
        return ActiveSubscriptionStatus.invalid;
      }

      if (!subscription.dateValid) {
        return ActiveSubscriptionStatus.expired;
      }

      return switch (result) {
        AdditionalSubscriptionStatus.authorized =>
          ActiveSubscriptionStatus.active,
        AdditionalSubscriptionStatus.rejected =>
          ActiveSubscriptionStatus.invalid,
        AdditionalSubscriptionStatus.unavailable =>
          ActiveSubscriptionStatus.unavailable,
      };
    } catch (_) {
      return ActiveSubscriptionStatus.unavailable;
    }
  }
}