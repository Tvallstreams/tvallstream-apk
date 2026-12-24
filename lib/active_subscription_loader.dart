import 'subscription_management_service.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'active_subscription.dart';
import 'active_subscription_service.dart';
import 'additional_provider_service.dart';
import 'subscription_service.dart';
import 'subscription_secure_storage.dart';
import 'subscription_selection_storage.dart';
import 'subscription_sync_service.dart';
import 'subscription_draft_storage.dart';

class ActiveSubscriptionLoadResult {
  final ActiveSubscriptionStatus status;
  final ActiveSubscription? subscription;

  const ActiveSubscriptionLoadResult(this.status, {this.subscription});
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
      final id = await const SubscriptionSelectionStorage().read(uid);

      if (client.auth.currentUser?.id != uid) {
        return invalid;
      }

      final drafts = await const SubscriptionDraftStorage().read(
        uid: uid,
        mac: primary.mac,
      );

      if (client.auth.currentUser?.id != uid) {
        return invalid;
      }

      final availableSubscriptions =
          await const SubscriptionManagementService().list();

      if (client.auth.currentUser?.id != uid) {
        return invalid;
      }

      final selectedId = id ?? 0;

      if (!availableSubscriptions.any(
        (item) => item.id == selectedId,
      )) {
        return invalid;
      }

      bool credentialsMatch(ActiveSubscription subscription) {
        String normalize(String value) =>
            value.trim().replaceFirst(RegExp(r'/+$'), '');

        final edits = drafts.where((item) => item['id'] == (id ?? 0)).toList();

        if (edits.isEmpty) return true;
        if (edits.length != 1) return false;

        final edit = edits.single;

        if (edit['confirmed'] == true) {
          return true;
        }

        return edit['dns_url'] is String &&
            normalize(edit['dns_url'] as String) ==
                normalize(subscription.dnsUrl) &&
            edit['username'] == subscription.username &&
            edit['password'] == subscription.password;
      }

      if (id == null) {
        if (!credentialsMatch(primary)) {
          return invalid;
        }
        return ActiveSubscriptionLoadResult(
          primary.dateValid
              ? ActiveSubscriptionStatus.active
              : ActiveSubscriptionStatus.expired,
          subscription: primary,
        );
      }

      final synced = await const SubscriptionSyncService().fetch(
        uid: uid,
        mac: primary.mac,
        subscriptionId: id,
      );

      if (client.auth.currentUser?.id != uid) {
        return invalid;
      }

      final active = synced.subscription;

      if (synced.status != ActiveSubscriptionStatus.active || active == null) {
        return ActiveSubscriptionLoadResult(synced.status);
      }

      if (!credentialsMatch(active)) {
        return invalid;
      }

      final provider = await const AdditionalProviderService().check(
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

      if (revision == null || provider.revision != revision) {
        return unavailable;
      }

      final status = await const ActiveSubscriptionService().check(active);

      if (status != ActiveSubscriptionStatus.active) {
        return unavailable;
      }

      if (client.auth.currentUser?.id != uid ||
          await const SubscriptionSelectionStorage().read(uid) != id) {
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

      final finalStatus = await const ActiveSubscriptionService().check(active);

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
