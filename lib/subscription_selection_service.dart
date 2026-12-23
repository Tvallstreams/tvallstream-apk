import 'package:supabase_flutter/supabase_flutter.dart';

import 'active_subscription_service.dart';
import 'additional_provider_service.dart';
import 'subscription_service.dart';
import 'subscription_secure_storage.dart';
import 'subscription_selection_storage.dart';
import 'subscription_sync_service.dart';
import 'device_identity.dart';

enum SubscriptionSelectionStatus {
  selected,
  credentialsRequired,
  rejected,
  expired,
  unavailable,
}

class SubscriptionSelectionService {
  const SubscriptionSelectionService();

  final _credentials = const SubscriptionSecureStorage();
  final _selection = const SubscriptionSelectionStorage();
  final _provider = const AdditionalProviderService();
  final _sync = const SubscriptionSyncService();

  Future<SubscriptionSelectionStatus> select({
    required int subscriptionId,
  }) async {
    final client = Supabase.instance.client;
    final uid = client.auth.currentUser?.id;

    if (uid == null) {
      return SubscriptionSelectionStatus.unavailable;
    }

    try {
      final mac = await DeviceIdentity.getFixedMac();

      if (mac == null || mac.trim().isEmpty) {
        return SubscriptionSelectionStatus.unavailable;
      }

      if (client.auth.currentUser?.id != uid) {
        return SubscriptionSelectionStatus.unavailable;
      }

      if (subscriptionId == 0) {
        final state = await const SubscriptionService().check(fixedMac: mac);

        if (client.auth.currentUser?.id != uid) {
          return SubscriptionSelectionStatus.unavailable;
        }

        switch (state.status) {
          case SubscriptionStatus.expired:
            return SubscriptionSelectionStatus.expired;
          case SubscriptionStatus.invalid:
          case SubscriptionStatus.unlinked:
            return SubscriptionSelectionStatus.rejected;
          case SubscriptionStatus.unavailable:
            return SubscriptionSelectionStatus.unavailable;
          case SubscriptionStatus.active:
            break;
        }

        final provider = await const SubscriptionService().checkProvider(
          fixedMac: mac,
        );

        if (client.auth.currentUser?.id != uid) {
          return SubscriptionSelectionStatus.unavailable;
        }

        switch (provider.status) {
          case ProviderStatus.expired:
            return SubscriptionSelectionStatus.expired;
          case ProviderStatus.rejected:
            return SubscriptionSelectionStatus.rejected;
          case ProviderStatus.unavailable:
            return SubscriptionSelectionStatus.unavailable;
          case ProviderStatus.active:
            break;
        }

        await _selection.selectPrimary(uid);

        return client.auth.currentUser?.id == uid
            ? SubscriptionSelectionStatus.selected
            : SubscriptionSelectionStatus.unavailable;
      }

      final synced = await _sync.fetch(
        uid: uid,
        mac: mac,
        subscriptionId: subscriptionId,
      );

      switch (synced.status) {
        case ActiveSubscriptionStatus.unavailable:
          return SubscriptionSelectionStatus.unavailable;

        case ActiveSubscriptionStatus.invalid:
          return SubscriptionSelectionStatus.rejected;

        case ActiveSubscriptionStatus.expired:
          return SubscriptionSelectionStatus.expired;

        case ActiveSubscriptionStatus.active:
          break;
      }

      final active = synced.subscription;

      if (active == null || client.auth.currentUser?.id != uid) {
        return SubscriptionSelectionStatus.unavailable;
      }

      final result = await _provider.check(
        subscriptionId: subscriptionId,
        dnsUrl: active.dnsUrl,
        username: active.username,
        password: active.password,
      );

      if (client.auth.currentUser?.id != uid) {
        return SubscriptionSelectionStatus.unavailable;
      }

      switch (result.status) {
        case ProviderStatus.expired:
          return SubscriptionSelectionStatus.expired;

        case ProviderStatus.rejected:
          return SubscriptionSelectionStatus.rejected;

        case ProviderStatus.unavailable:
          return SubscriptionSelectionStatus.unavailable;

        case ProviderStatus.active:
          break;
      }

      final revision = active.revision;

      if (revision == null || revision != result.revision) {
        return SubscriptionSelectionStatus.unavailable;
      }

      final status = await const ActiveSubscriptionService().check(active);

      if (status != ActiveSubscriptionStatus.active ||
          client.auth.currentUser?.id != uid) {
        return SubscriptionSelectionStatus.unavailable;
      }

      await _credentials.save(
        uid: uid,
        subscriptionId: subscriptionId,
        title: synced.title ?? '',
        dnsUrl: active.dnsUrl,
        username: active.username,
        password: active.password,
        revision: revision,
      );

      final finalStatus = await const ActiveSubscriptionService().check(active);

      if (finalStatus != ActiveSubscriptionStatus.active ||
          client.auth.currentUser?.id != uid) {
        return SubscriptionSelectionStatus.unavailable;
      }

      await _selection.select(uid: uid, subscriptionId: subscriptionId);

      if (client.auth.currentUser?.id != uid) {
        return SubscriptionSelectionStatus.unavailable;
      }

      return SubscriptionSelectionStatus.selected;
    } catch (_) {
      return SubscriptionSelectionStatus.unavailable;
    }
  }
}
