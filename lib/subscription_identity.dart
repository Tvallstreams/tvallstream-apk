class SubscriptionIdentity {
  final String uid;
  final String mac;
  final int? subscriptionId;

  const SubscriptionIdentity({
    required this.uid,
    required this.mac,
    this.subscriptionId,
  });

  bool get isPrimary => subscriptionId == null;

  String get namespace => isPrimary
      ? '${uid}_$mac'
      : '${uid}_${mac}_additional_$subscriptionId';

  String get cacheIdentity => isPrimary
      ? '$uid:$mac'
      : '$uid:$mac:additional:$subscriptionId';

  String get favoritesKey =>
      'favorites_v1_$namespace';

  String get lastLiveKey =>
      'last_live_v1_$namespace';

  String recentKey({
    required String dnsUrl,
    required String username,
  }) =>
      'recent_live_v1_${namespace}_${Uri.encodeComponent(dnsUrl)}_${Uri.encodeComponent(username)}';
}