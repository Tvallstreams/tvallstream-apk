import 'subscription_deleted_storage.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'device_identity.dart';
import 'subscription_draft_storage.dart';

class ManagedSubscription {
  final int id;
  final String title;
  final String username;
  final String password;
  final String dnsUrl;
  final bool active;
  final String? configRevision;

  const ManagedSubscription({
    required this.id,
    required this.title,
    required this.username,
    required this.password,
    required this.dnsUrl,
    required this.active,
    this.configRevision,
  });

  bool get isPrimary => id == 0;
}

class SubscriptionManagementService {
  const SubscriptionManagementService();

  Future<void> delete(ManagedSubscription item) async {
    final client = Supabase.instance.client;
    final uid = client.auth.currentUser?.id;
    final mac = await DeviceIdentity.getFixedMac();

    if (uid == null ||
        mac == null ||
        mac.trim().isEmpty ||
        client.auth.currentUser?.id != uid) {
      throw StateError('Session unavailable');
    }

    const storage = SubscriptionDraftStorage();
    const deletedStorage = SubscriptionDeletedStorage();

    final drafts = await storage.read(uid: uid, mac: mac);
    final deleted = await deletedStorage.read(uid: uid, mac: mac);

    if (client.auth.currentUser?.id != uid) {
      throw StateError('Session changed');
    }

    if (item.id >= 0) {
      final revision = item.configRevision;

      if (revision == null || revision.isEmpty) {
        throw StateError('Configuration revision unavailable');
      }

      deleted[item.id] = revision;
      await deletedStorage.save(
        uid: uid,
        mac: mac,
        revisions: deleted,
      );
    }

    drafts.removeWhere((draft) => draft['id'] == item.id);

    await storage.save(
      uid: uid,
      mac: mac,
      items: drafts,
    );

    if (client.auth.currentUser?.id != uid) {
      throw StateError('Session changed');
    }
  }

  Future<List<ManagedSubscription>> list() async {
    final client = Supabase.instance.client;
    final uid = client.auth.currentUser?.id;
    final mac = await DeviceIdentity.getFixedMac();

    if (uid == null ||
        mac == null ||
        mac.trim().isEmpty ||
        client.auth.currentUser?.id != uid) {
      throw StateError('Session unavailable');
    }

    final rows = await client
        .rpc('app_consultar_subscricoes_gestao', params: {'p_mac': mac})
        .timeout(const Duration(seconds: 15));

    if (rows is! List || client.auth.currentUser?.id != uid) {
      throw StateError('Subscriptions unavailable');
    }

    final revisionRows = await client
        .rpc('app_consultar_config_revisions', params: {'p_mac': mac})
        .timeout(const Duration(seconds: 15));

    if (revisionRows is! List ||
        client.auth.currentUser?.id != uid) {
      throw StateError('Configuration revisions unavailable');
    }

    final revisions = <int, String>{
      for (final row in revisionRows)
        row['id'] as int: row['config_revision'] as String,
    };

    final items = <ManagedSubscription>[];

    for (final raw in rows) {
      final row = Map<String, dynamic>.from(raw as Map);
      final id = row['id'];
      final state = row['estado'];

      if (id is! int || id < 0 || !['active', 'inactive'].contains(state)) {
        throw StateError('Invalid subscription');
      }

      final password = await client
          .rpc(
            'app_consultar_password_gestao',
            params: {'p_mac': mac, 'p_subscricao_id': id},
          )
          .timeout(const Duration(seconds: 15));

      if (client.auth.currentUser?.id != uid || password is! String) {
        throw StateError('Credentials unavailable');
      }

      items.add(
        ManagedSubscription(
          id: id,
          title: row['title'] as String,
          username: row['username'] as String,
          password: password,
          dnsUrl: row['dns_url'] as String,
          active: state == 'active',
          configRevision: revisions[id],
        ),
      );
    }

    final drafts = await const SubscriptionDraftStorage().read(
      uid: uid,
      mac: mac,
    );

    if (client.auth.currentUser?.id != uid) {
      throw StateError('Session changed');
    }

    String normalize(String value) =>
        value.trim().replaceFirst(RegExp(r'/+$'), '');

    final merged = <ManagedSubscription>[...items];
    final reconciled = <Map<String, dynamic>>[];
    var changed = false;

    const deletedStorage = SubscriptionDeletedStorage();
    final deleted = await deletedStorage.read(uid: uid, mac: mac);
    var deletedChanged = false;

    for (final draft in drafts) {
      final id = draft['id'] as int;

      if (id >= 0 &&
          draft['confirmed'] == true &&
          !items.any((item) => item.id == id)) {
        changed = true;
        continue;
      }

      if (id >= 0 && draft['confirmed'] == true) {
        final current = items.where((item) => item.id == id).toList();

        if (current.length == 1) {
          final item = current.single;

          final updated = <String, dynamic>{
            ...draft,
            'dns_url': item.dnsUrl,
            'username': item.username,
            'password': item.password,
          };

          reconciled.add(updated);

          if (draft['dns_url'] != item.dnsUrl ||
              draft['username'] != item.username ||
              draft['password'] != item.password) {
            changed = true;
          }

          final index = merged.indexWhere((entry) => entry.id == id);

          merged[index] = ManagedSubscription(
            id: id,
            title: draft['title'] as String,
            username: item.username,
            password: item.password,
            dnsUrl: item.dnsUrl,
            active: item.active,
            configRevision: item.configRevision,
          );

          continue;
        }
      }
      final title = draft['title'] as String;
      final dns = draft['dns_url'] as String;
      final username = draft['username'] as String;
      final password = draft['password'] as String;

      final matches = items
          .where(
            (item) =>
                (id < 0 || item.id == id) &&
                normalize(item.dnsUrl) == normalize(dns) &&
                item.username == username &&
                item.password == password,
          )
          .toList();

      final authorized = matches.length == 1 ? matches.single : null;

      final displayId = authorized?.id ?? id;

      if (authorized != null && authorized.active &&
          draft['confirmed'] != true &&
          deleted.remove(authorized.id) != null) {
        deletedChanged = true;
      }

      if (id < 0 && authorized != null) {
        final existing = drafts.any((other) => other['id'] == displayId);

        final alreadyMatched = reconciled.any(
          (other) => other['id'] == displayId,
        );

        if (existing || alreadyMatched) {
          reconciled.add(draft);
          continue;
        }

        changed = true;
      }

      final confirmed = authorized?.active == true;

      if (draft['confirmed'] != confirmed) {
        changed = true;
      }

      reconciled.add({...draft, 'id': displayId, 'confirmed': confirmed});

      final entry = ManagedSubscription(
        id: displayId,
        title: title,
        username: username,
        password: password,
        dnsUrl: dns,
        active: authorized?.active ?? false,
        configRevision: authorized?.configRevision,
      );

      final index = merged.indexWhere((item) => item.id == displayId);

      if (index >= 0) {
        merged[index] = entry;
      } else {
        merged.add(entry);
      }
    }

    if (client.auth.currentUser?.id != uid) {
      throw StateError('Session changed');
    }

    if (changed) {
      await const SubscriptionDraftStorage().save(
        uid: uid,
        mac: mac,
        items: reconciled,
      );
    }

    if (client.auth.currentUser?.id != uid) {
      throw StateError('Session changed');
    }

    if (deletedChanged) {
      await deletedStorage.save(
        uid: uid,
        mac: mac,
        revisions: deleted,
      );
    }

    if (client.auth.currentUser?.id != uid) {
      throw StateError('Session changed');
    }

    return List.unmodifiable(
      merged.where(
        (item) =>
            !deleted.containsKey(item.id) ||
            deleted[item.id] != item.configRevision,
      ),
    );
  }
}
