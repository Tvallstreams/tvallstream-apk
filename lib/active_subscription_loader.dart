import 'package:supabase_flutter/supabase_flutter.dart';

import 'active_subscription.dart';
import 'active_subscription_service.dart';
import 'additional_provider_service.dart';
import 'subscription_service.dart';
import 'subscription_secure_storage.dart';
import 'subscription_selection_storage.dart';
import 'subscription_sync_service.dart';

class ActiveSubscriptionLoadResult {
  final ActiveSubscriptionStatus status;
  final ActiveSubscription? subscription;

  const ActiveSubscriptionLoadResult(
    this.status, {
    this.subscription,
  });
}

class ActiveSubscriptionLoader {
  const ActiveSubscriptionLoader();

  Future<ActiveSubscriptionLoadResult> load({
    required ActiveSubscription primary,
  }) async {
    const unavailable = ActiveSubscriptionLoadResult(
      ActiveSubscriptionStatus.unavailable,
    );

    const invalid = ActiveSubscriptionLoadResult(
      ActiveSubscriptionStatus.invalid,
    );

    final client = Supabase.instance.client;
    final uid = client.auth.currentUser?.id;

    if (uid == null || uid != primary.uid) {
      return invalid;
    }

    try {
      final id = await const SubscriptionSelectionStorage()
          .read(uid);

      if (client.auth.currentUser?.id != uid) {
        return invalid;
      }

      if (id == null) {
        return ActiveSubscriptionLoadResult(
          primary.dateValid
              ? ActiveSubscriptionStatus.active
              : ActiveSubscriptionStatus.expired,
          subscription: primary,
        );
      }

      final synced =
          await const SubscriptionSyncService().fetch(
        uid: uid,
        mac: primary.mac,
        subscriptionId: id,
      );

      if (client.auth.currentUser?.id != uid) {
        return invalid;
      }

      final active = synced.subscription;

      if (synced.status != ActiveSubscriptionStatus.active ||
          active == null) {
        return ActiveSubscriptionLoadResult(synced.status);
      }

      final provider =
          await const AdditionalProviderService().check(
        subscriptionId: id,
        dnsUrl: active.dnsUrl,
        username: active.username,
        password: active.password,
      );

      if (client.auth.currentUser?.id != uid) {
        return invalid;
      }

      switch (provider.status) {
        case ProviderStatus.unavailable:
          return unavailable;

        case ProviderStatus.expired:
          return const ActiveSubscriptionLoadResult(
            ActiveSubscriptionStatus.expired,
          );

        case ProviderStatus.rejected:
          return unavailable;

        case ProviderStatus.active:
          break;
      }

      final revision = active.revision;

      if (revision == null ||
          provider.revision != revision) {
        return unavailable;
      }

      final status =
          await const ActiveSubscriptionService()
              .check(active);

      if (status != ActiveSubscriptionStatus.active) {
        return unavailable;
      }

      if (client.auth.currentUser?.id != uid ||
          await const SubscriptionSelectionStorage()
              .read(uid) != id) {
        return unavailable;
      }

      await const SubscriptionSecureStorage().save(
        uid: uid,
        subscriptionId: id,
        title: synced.title ?? '',
        dnsUrl: active.dnsUrl,
        username: active.username,
        password: active.password,
        revision: revision,
      );

      if (client.auth.currentUser?.id != uid) {
        return invalid;
      }

      final finalStatus =
          await const ActiveSubscriptionService()
              .check(active);

      if (finalStatus != ActiveSubscriptionStatus.active) {
        return unavailable;
      }

      return ActiveSubscriptionLoadResult(
        ActiveSubscriptionStatus.active,
        subscription: active,
      );
    } catch (_) {
      return unavailable;
    }
  }
}