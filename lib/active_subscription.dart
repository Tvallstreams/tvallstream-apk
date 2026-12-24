import 'subscription_identity.dart';

class ActiveSubscription {
  final String uid;
  final String mac;
  final int? subscriptionId;
  final String dnsUrl;
  final String username;
  final String password;
  final String expireDate;
  final String? revision;

  const ActiveSubscription({
    required this.uid,
    required this.mac,
    required this.dnsUrl,
    required this.username,
    required this.password,
    required this.expireDate,
    this.subscriptionId,
    this.revision,
  });

  bool get isPrimary => subscriptionId == null;

  bool get hasValidRevision =>
      isPrimary ||
      (revision != null && revision!.isNotEmpty);

  bool get dateValid {
    final expiry = DateTime.tryParse(expireDate);
    if (expiry == null) return false;

    final now = DateTime.now();

    return !DateTime(
      expiry.year, expiry.month, expiry.day,
    ).isBefore(
      DateTime(now.year, now.month, now.day),
    );
  }

  SubscriptionIdentity get identity =>
      SubscriptionIdentity(
        uid: uid,
        mac: mac,
        subscriptionId: subscriptionId,
      );
}