// dashboard_page.dart - BUILD 269 CHANNEL NUMBERING TEST 01
import 'dart:convert';
import 'dart:async';
import 'dart:io';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;
import 'player_page.dart';
import 'movie_details_page.dart';
import 'series_details_page.dart';
import 'playback/media3_live_preview.dart';
import 'epg_service.dart';
import 'catchup_service.dart';
import 'catchup_page.dart';
import 'playback/media3_live_controller.dart';
import 'content_cache.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'l10n/app_localizations.dart';
import 'welcome_page.dart';
import 'stream_settings.dart';
import 'parental_control.dart';
import 'pin_dialog.dart';
import 'subscription_identity.dart';
import 'active_subscription.dart';
import 'active_subscription_service.dart';

class DashboardPage extends StatefulWidget {
  final String dnsUrl; final String username; final String password; final String expireDate; final String mac;
  final String initialSection;
  final bool fromHome;
  final String? startupChannelId;
  final int? subscriptionId;
  final String? subscriptionRevision;
  const DashboardPage({super.key, required this.mac, required this.dnsUrl, required this.username, required this.password, required this.expireDate, this.initialSection = 'live', this.fromHome = false, this.startupChannelId, this.subscriptionId, this.subscriptionRevision});
  @override State<DashboardPage> createState()=> _DState();
}

class _DState extends State<DashboardPage> {
  SubscriptionIdentity get _identity => SubscriptionIdentity(
    uid: _sessionUid ?? '',
    mac: widget.mac,
    subscriptionId: widget.subscriptionId,
  );
  late final Media3LiveController _live = Media3LiveController(
    isAuthorized: () => mounted && !_leaving && _authorized &&
        !_licenseUnavailable && _dateValid && tab == 'live' &&
        _sessionUid != null && Supabase.instance.client.auth.currentUser?.id == _sessionUid,
    onChannelReady: (channel) {
      final id = _selectedLiveId;
      if (id != null && mounted && !_leaving) {
        unawaited(_saveLastLive(_identity.lastLiveKey, id));
        _recordRecent(id);
      }
    },
  );
  final List<String> _recentIds = [];
  Future<void> _recentWrites = Future<void>.value();
  String get _recentKey => _identity.recentKey(
    dnsUrl: widget.dnsUrl,
    username: widget.username,
  );

  Future<void> _loadRecents() async {
    final uid = _sessionUid;
    if (uid == null) return;
    try {
      final prefs = await SharedPreferences.getInstance();
      if (!mounted || _leaving || Supabase.instance.client.auth.currentUser?.id != uid) return;
      final saved = prefs.getStringList(_recentKey) ?? [];
      setState(() {
        final merged = <String>{..._recentIds, ...saved}.where((id) => id.isNotEmpty).take(30).toList();
        _recentIds..clear()..addAll(merged);
        _filteredCache = null;
      });
    } catch (_) {}
  }

  void _recordRecent(String id) {
    final uid = _sessionUid;
    if (!mounted || _leaving || uid == null || id.isEmpty ||
        Supabase.instance.client.auth.currentUser?.id != uid) return;
    setState(() {
      _recentIds.remove(id);
      _recentIds.insert(0, id);
      if (_recentIds.length > 30) _recentIds.removeRange(30, _recentIds.length);
      _filteredCache = null;
    });
    final key = _recentKey;
    final snapshot = List<String>.of(_recentIds);
    _recentWrites = _recentWrites.then<void>((_) async {
      try {
        final prefs = await SharedPreferences.getInstance();
        await prefs.setStringList(key, snapshot);
      } catch (_) {}
    });
  }

  String _recentLabel(BuildContext context) => switch (Localizations.localeOf(context).languageCode) {
    'pt' => 'Recentes', 'es' => 'Recientes', 'fr' => 'Récents',
    'de' => 'Zuletzt gesehen', 'it' => 'Recenti', 'nl' => 'Recent bekeken',
    _ => 'Recent',
  };

  final _epgService = const EpgService();
  EpgResult _epg = const EpgResult();
  Timer? _epgTimer;
  int _epgGeneration = 0;
  bool _epgLoading = false;

  Future<void> _refreshEpg(String id) async {
    final generation = ++_epgGeneration;
    if (!mounted || _leaving || !_authorized || tab != 'live') return;
    setState(() => _epgLoading = true);
    final result = await _epgService.getShortEpg(dns: widget.dnsUrl,
      username: widget.username, password: widget.password, streamId: id);
    if (!mounted || _leaving || generation != _epgGeneration ||
        tab != 'live' || _selectedLiveId != id || !_authorized ||
        Supabase.instance.client.auth.currentUser?.id != _sessionUid) return;
    setState(() { _epg = result; _epgLoading = false; });
  }

  void _startEpg(String id) {
    _epgTimer?.cancel();
    _epg = const EpgResult();
    unawaited(_refreshEpg(id));
    _epgTimer = Timer.periodic(const Duration(minutes: 1), (_) {
      if (!_epgLoading) unawaited(_refreshEpg(id));
    });
  }

  Widget _epgPanel(BuildContext context) {
    final l = AppLocalizations.of(context);
    final labels = switch (Localizations.localeOf(context).languageCode) {
      'pt' => ['Agora', 'A seguir', 'EPG indisponível'],
      'es' => ['Ahora', 'A continuación', 'EPG no disponible'],
      'fr' => ['Maintenant', 'Ensuite', 'EPG indisponible'],
      'de' => ['Jetzt', 'Danach', 'EPG nicht verfügbar'],
      'it' => ['Ora', 'A seguire', 'EPG non disponibile'],
      'nl' => ['Nu', 'Hierna', 'EPG niet beschikbaar'],
      _ => ['Now', 'Next', 'EPG unavailable'],
    };
    if (_selectedLiveId == null) return const SizedBox.shrink();
    if (!_epg.available) return Text(_epgLoading ? l.loading : labels[2],
      style: const TextStyle(color: mutedText, fontSize: 12));
    final current = _epg.current;
    final next = _epg.next;
    String time(DateTime date) => MaterialLocalizations.of(context).formatTimeOfDay(
      TimeOfDay.fromDateTime(date), alwaysUse24HourFormat: true);
    Widget programme(String label, EpgProgramme p) => Text(
      '$label · ${time(p.start)}–${time(p.end)} · ${p.title}',
      maxLines: 2, overflow: TextOverflow.ellipsis,
      style: const TextStyle(color: focusText, fontSize: 12));
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
      if (current != null) ...[programme(labels[0], current),
        const SizedBox(height: 4), LinearProgressIndicator(value: current.progress, color: gold)],
      if (next != null) ...[const SizedBox(height: 4), programme(labels[1], next)],
      if (current == null && next == null) Text(labels[2]),
    ]);
  }

  final _catchup = const CatchupService();

  bool get _catchupAuthorized => mounted && !_leaving && _authorized &&
      !_licenseUnavailable && _dateValid && tab == 'live' &&
      _sessionUid != null && Supabase.instance.client.auth.currentUser?.id == _sessionUid;

  dynamic get _catchupChannel {
    for (final item in allItems) {
      if (_liveId(item) == _selectedLiveId) return item;
    }
    return null;
  }

  // Derive the offset for this particular programme, not today's offset.
  // Refuse ambiguous responses instead of guessing the server timezone.
  Future<Duration?> _archiveOffset(String id, EpgProgramme programme) async {
    final base = Uri.tryParse(dnsApi);
    if (base == null || !['http', 'https'].contains(base.scheme) ||
        base.host.isEmpty || base.userInfo.isNotEmpty || base.hasQuery || base.hasFragment) return null;
    final endpoint = base.replace(path: '${base.path.replaceFirst(RegExp(r'/+$'), '')}/player_api.php',
      queryParameters: {'username': widget.username, 'password': widget.password,
        'action': 'get_simple_data_table', 'stream_id': id});
    final client = http.Client();
    try {
      final request = http.Request('GET', endpoint)..followRedirects = false..headers.addAll(apiHeaders);
      final response = await client.send(request).timeout(const Duration(seconds: 15));
      if (response.statusCode != 200) return null;
      final body = await response.stream.bytesToString().timeout(const Duration(seconds: 15));
      if (!_catchupAuthorized) return null;
      final data = jsonDecode(body);
      if (data is! Map || data['epg_listings'] is! List) return null;
      final offsets = <Duration>{};
      for (final row in data['epg_listings']) {
        if (row is! Map) continue;
        final stamp = int.tryParse('${row['start_timestamp']}');
        if (stamp != programme.start.millisecondsSinceEpoch ~/ 1000) continue;
        final raw = (row['start'] ?? '').toString().trim();
        if (!RegExp(r'^\d{4}-\d{2}-\d{2}[ T]\d{2}:\d{2}:\d{2}$').hasMatch(raw)) continue;
        final wall = DateTime.tryParse('${raw}Z');
        if (wall == null) continue;
        final offset = wall.difference(programme.start.toUtc());
        if (offset.inMinutes >= -720 && offset.inMinutes <= 840 && offset.inSeconds % 60 == 0) offsets.add(offset);
      }
      return offsets.length == 1 ? offsets.single : null;
    } catch (_) { return null; }
    finally { client.close(); }
  }

  Future<void> _openCatchup() async {
    final channel = _catchupChannel;
    if (!_catchupAuthorized || _openingContent || _switching ||
        !_catchup.supportsCatchup(channel) || ModalRoute.of(context)?.isCurrent != true) return;
    final id = _liveId(channel);
    final previousFocus = FocusManager.instance.primaryFocus;
    setState(() => _openingContent = true);
    try {
      final programme = await Navigator.of(context).push<EpgProgramme>(MaterialPageRoute(
        builder: (_) => CatchupPage(dns: widget.dnsUrl, username: widget.username,
          password: widget.password, channel: channel, isAuthorized: () => _catchupAuthorized)));
      if (programme == null || !_catchupAuthorized) return;
      if (!await _allowContent(channel) || !_catchupAuthorized) return;
      final offset = await _archiveOffset(id, programme);
      if (!_catchupAuthorized) return;
      if (offset == null) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(AppLocalizations.of(context).error)));
        return;
      }
      final uri = _catchup.buildPlaybackUri(dns: widget.dnsUrl, username: widget.username,
        password: widget.password, channel: channel, programme: programme, serverUtcOffset: offset);
      if (uri == null) return;
      final alt = _catchup.buildPlaybackUri(dns: widget.dnsUrl, username: widget.username,
        password: widget.password, channel: channel, programme: programme, serverUtcOffset: offset, extension: 'm3u8');
      await _live.stop();
      if (_live.releaseUncertain) {
        throw StateError('LIVE_RELEASE_UNCERTAIN');
      }
      if (!_catchupAuthorized || ModalRoute.of(context)?.isCurrent != true) return;
      await Navigator.of(context).push(MaterialPageRoute(builder: (_) => PlayerPage(
        title: programme.title, url: uri.toString(), urlAlt: alt?.toString(), type: 'vod',
        isAuthorized: () => _catchupAuthorized)));
      // Resume only after the archive player has completed its shutdown.
      // The PlayerPage shutdown contract must be updated before testing.
      if (_catchupAuthorized && ModalRoute.of(context)?.isCurrent == true) {
        await _live.playChannel(LiveChannel(title: (channel['name'] ?? '').toString(),
          url: _urlLive(channel), urlAlt: _urlLive(channel, extension: StreamSettings.instance.alternativeExtension)));
      }
    } catch (_) {
      if (mounted && !_leaving) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(AppLocalizations.of(context).error)));
    } finally {
      _returnedAt = DateTime.now();
      if (mounted && !_leaving) {
        setState(() => _openingContent = false);
        if (previousFocus?.context != null && previousFocus!.canRequestFocus) previousFocus.requestFocus();
      }
    }
  }

  String? _selectedLiveId;
  bool _fullscreen = false;
  bool _switching = false;
  final GlobalKey _liveSurfaceKey = GlobalKey();
  FocusNode? _previousLiveFocus;
  List<dynamic> _fullscreenChannels = [];
  bool _fullscreenZapping = false;

  final FocusNode _lastLiveFocus = FocusNode();

  void _wrapLiveList(bool toLast, int count) {
    if (!mounted || _leaving || _fullscreen ||
        tab != 'live' || _switching ||
        count <= 1 || !scrollCtrl.hasClients) return;

    final category = selCat;
    final search = query;
    final target = toLast ? _lastLiveFocus : _firstLiveFocus;
    final position = scrollCtrl.position;

    scrollCtrl.jumpTo(toLast
        ? position.maxScrollExtent
        : position.minScrollExtent);

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || _leaving || _fullscreen ||
          tab != 'live' || _switching ||
          selCat != category || query != search ||
          ModalRoute.of(context)?.isCurrent != true) return;

      if (target.context != null && target.canRequestFocus) {
        target.requestFocus();
      }
    });

    WidgetsBinding.instance.ensureVisualUpdate();
  }

  Future<void> _zapFullscreen(int delta) async {
    if (!mounted || !_fullscreen || _fullscreenZapping || _leaving ||
        !_authorized || _licenseUnavailable || _openingContent || _switching) return;
    final index = _fullscreenChannels.indexWhere((item) => _liveId(item) == _selectedLiveId);
    final count = _fullscreenChannels.length;
    if (index < 0 || count <= 1) return;
    final next = (index + delta) % count;
    _fullscreenZapping = true;
    try {
      final item = _fullscreenChannels[next];
      await _selectLive(item);
    } catch (_) {
      if (mounted && !_leaving) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(AppLocalizations.of(context).error)));
      }
    } finally {
      _fullscreenZapping = false;
    }
  }


  bool _pinPending = false;
  bool get _contentAuthorized => mounted && !_leaving && _authorized &&
      !_licenseUnavailable && _dateValid &&
      Supabase.instance.client.auth.currentUser?.id == _sessionUid && _sessionUid != null;

  Future<bool> _allowContent(dynamic item) async {
    if (!_contentAuthorized || _pinPending || ModalRoute.of(context)?.isCurrent != true) return false;
    _pinPending = true;
    final section = tab;
    try {
      final parental = ParentalControl.instance;
      await parental.load();
      if (!_contentAuthorized || tab != section || ModalRoute.of(context)?.isCurrent != true) return false;
      final id = (item['category_id'] ?? '').toString();
      final matching = categories.where((c) => c['category_id'].toString() == id);
      final category = matching.isEmpty ? null : matching.first;
      bool adult(dynamic value) => ['1', 'true', 'yes'].contains(value.toString().toLowerCase());
      final protected = parental.requiresPin(section: section, categoryId: id,
        categoryName: (category?['category_name'] ?? '').toString(),
        contentName: (item['name'] ?? '').toString(),
        providerAdult: adult(item['is_adult']) || adult(category?['is_adult']));
      // Missing category metadata must not silently bypass protection.
      if (protected || category == null) {
        final pin = await showPinDialog(context);
        if (pin == null) return false;
      }
      return _contentAuthorized && tab == section && ModalRoute.of(context)?.isCurrent == true;
    } catch (_) {
      if (mounted && !_leaving) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(AppLocalizations.of(context).error)));
      return false;
    } finally { _pinPending = false; }
  }

  Future<void> _selectLive(dynamic item, {bool startup = false}) async {
    if (!_authorized || _licenseUnavailable || _leaving || _switching || _openingContent || tab != 'live') return;
    final id = _liveId(item);
    if (id.isEmpty) return;
    if (_selectedLiveId == id && _live.hasChannel && !_live.failed) {
      if (!_live.loading) _expandLive();
      return;
    }
    if (!await _allowContent(item)) return;
    if (!_contentAuthorized || tab != 'live' || _switching || _openingContent) return;
    setState(() => _selectedLiveId = id);
    _startEpg(id);
    final channel = LiveChannel(title: (item['name'] ?? 'Canal').toString(),
        url: _urlLive(item), urlAlt: _urlLive(item, extension: StreamSettings.instance.alternativeExtension));
    final pending = _live.playChannel(channel);
    if (startup) _expandLive();
    await pending;
  }

  void _expandLive() {
    if (!mounted || _leaving || !_live.hasChannel || _fullscreen) return;
    _previousLiveFocus = FocusManager.instance.primaryFocus;
    _fullscreenChannels = List<dynamic>.of(filtered);
    setState(() => _fullscreen = true);
  }

  void _collapseLive() {
    if (!mounted || !_fullscreen) return;
    setState(() => _fullscreen = false);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || _leaving) return;
      final index = filtered.indexWhere((item) => _liveId(item) == _selectedLiveId);
      if (index >= 0 && scrollCtrl.hasClients) {
        scrollCtrl.jumpTo((index * 64.0).clamp(0.0, scrollCtrl.position.maxScrollExtent).toDouble());
      }
      final node = _previousLiveFocus;
      if (index < 0 && node?.context != null && node!.canRequestFocus) { node.requestFocus(); }
      else { _homeFocus.requestFocus(); }
    });
  }

  Future<void> _switchTab(String next) async {
    if (_switching || _leaving || _openingContent || _pinPending || next == tab) return;
    setState(() => _switching = true);
    try {
      if (tab == 'live') {
        _epgTimer?.cancel();
        _epgGeneration++;
        _epgLoading = false;
        await _live.stop();
        if (!mounted || _leaving) return;

        if (_live.releaseUncertain) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text(AppLocalizations.of(context).error)),
          );
          return;
        }
        setState(() { _selectedLiveId = null; _fullscreen = false; });
      }
      await _loadTab(next);
    } finally {
      if (mounted && !_leaving) setState(() => _switching = false);
    }
  }

  Widget _preview() => ListenableBuilder(
    key: _liveSurfaceKey,
    listenable: _live,
    builder: (context, _) => Media3LivePreview(
      controller: _live.controller, channelName: _live.channelName,
      loading: _live.loading, failed: _live.failed, fullscreen: _fullscreen,
      recovering: _live.recovering, buffering: _live.buffering,
      onFullscreen: _fullscreen ? _collapseLive : _expandLive,
      onRetry: () => unawaited(_live.retry()),
    ),
  );

  String tab='live'; List allItems=[]; List categories=[]; String selCat='all'; bool loading=true;
  int page = 0;
  static const pageSize = 25;
  String query = '';
  final FocusNode _searchButtonFocus = FocusNode();
  final FocusNode _homeFocus = FocusNode();
  final FocusNode _firstLiveFocus = FocusNode(debugLabel: 'First LIVE channel');
  DateTime _lastBack = DateTime.fromMillisecondsSinceEpoch(0);
  final categoryCtrl = ScrollController();
  final Set<String> favorites = {};
  String get favoriteStorage => _identity.favoritesKey;
  String itemKey(dynamic item) => '$tab:${item['stream_id'] ?? item['series_id'] ?? item['id']}';
  Future<void> loadFavorites() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      if (!mounted) return;
      setState(() { favorites.addAll(prefs.getStringList(favoriteStorage) ?? []); _filteredCache = null; });
    } catch (_) { /* Local preferences unavailable. */ }
  }
  Future<void> toggleFavorite(dynamic item) async {
    final key = itemKey(item);
    setState(() { if (!favorites.remove(key)) favorites.add(key); _filteredCache = null; });
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setStringList(favoriteStorage, favorites.toList());
    } catch (_) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(AppLocalizations.of(context).error)));
    }
  }
  final ScrollController scrollCtrl=ScrollController();

  Map<String,String> get apiHeaders => {'User-Agent':'Mozilla/5.0','Accept':'application/json'};
  String get dnsPanel{ var d=widget.dnsUrl.trim(); if(d.endsWith('/')) d=d.substring(0,d.length-1); if(!d.startsWith('http')) d='https://$d'; return d; }
  String get dnsVideo => dnsPanel; String get dnsApi => dnsPanel;
  List<String> get tabNames=> ['live','vod','series'];

  String loadError = '';
  int _loadGeneration = 0;
  Timer? _licenseTimer;
  Timer? _contentTimer;
  bool _refreshing = false;
  bool _checking = false;
  bool _leaving = false;
  bool _authorized = false;
  final Stopwatch _licenseAge = Stopwatch();
  String? _sessionUid;
  bool _licenseUnavailable = false;

  bool get _dateValid {
    final expiry = DateTime.tryParse(widget.expireDate);
    final now = DateTime.now();
    return expiry != null && !DateTime(expiry.year, expiry.month, expiry.day)
        .isBefore(DateTime(now.year, now.month, now.day));
  }

  Future<void> _retryLoad() async {
    await _checkLicense();
    if (mounted && _authorized && !_leaving && !_licenseUnavailable && !loading) {
      await _loadTab(tab, background: allItems.isNotEmpty, force: true);
    }
  }

  @override void initState(){
    super.initState();
    tab = tabNames.contains(widget.initialSection) ? widget.initialSection : 'live';
    loadFavorites();
    _sessionUid = Supabase.instance.client.auth.currentUser?.id;
    unawaited(_loadRecents());
    _start();
    _licenseTimer = Timer.periodic(const Duration(seconds: 60), (_) => _checkLicense());
    _contentTimer = Timer.periodic(const Duration(minutes: 5), (_) {
      if (!mounted || _leaving || _checking || loading || _refreshing ||
          _openingContent || ModalRoute.of(context)?.isCurrent != true) return;
      unawaited(_loadTab(tab, background: true));
    });

  }
  Future<void> _start() async {
    await _checkLicense();
    if (!mounted || !_authorized || _leaving || _licenseUnavailable) return;
    await _loadTab(tab);
    final id = widget.startupChannelId;
    if (id == null || !mounted || _leaving || !_authorized || allItems.isEmpty || tab != 'live' ||
        ModalRoute.of(context)?.isCurrent != true) return;
    final index = allItems.indexWhere((item) => _liveId(item) == id);
    if (index < 0) {
      _returnHome();
      return;
    }
    final item = allItems[index];
    setState(() { selCat = 'all'; query = ''; page = 0; _filteredCache = null; });
    await _selectLive(item, startup: true);
  }

  String _liveId(dynamic item) => (item['stream_id'] ?? item['id'] ?? '').toString();

  Future<void> _saveLastLive(String key, String id) async {
    if (id.isEmpty) return;
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(key, id);
    } catch (_) { /* Local preferences unavailable. */ }
  }

  Future<ActiveSubscriptionStatus> _checkAdditionalLicense(
    String uid,
  ) async {
    final subscription = ActiveSubscription(
      uid: uid,
      mac: widget.mac,
      subscriptionId: widget.subscriptionId,
      dnsUrl: widget.dnsUrl,
      username: widget.username,
      password: widget.password,
      expireDate: widget.expireDate,
      revision: widget.subscriptionRevision,
    );

    return const ActiveSubscriptionService()
        .check(subscription);
  }

  Future<void> _checkLicense() async {
    if(_checking || _leaving || !mounted) return;
    _checking = true;
    try {
      final client = Supabase.instance.client;
      final uid = client.auth.currentUser?.id;
      if(uid == null || uid != _sessionUid || !_dateValid) { _goBack(); return; }
      if (widget.subscriptionId != null) {
        final status = await _checkAdditionalLicense(uid);

        if (!mounted || _leaving) return;

        if (client.auth.currentUser?.id != uid) {
          _goBack();
          return;
        }

        if (status == ActiveSubscriptionStatus.unavailable) {
          setState(() {
            _authorized = false;
            _licenseUnavailable = true;
          });
          await _live.stop();
          return;
        }

        if (status != ActiveSubscriptionStatus.active) {
          _goBack();
          return;
        }
      } else {
      final row = await client.from('mac_users')
          .select('mac_address,dns_url,username,password,expire_date')
          .eq('auth_user_id', uid).maybeSingle()
          .timeout(const Duration(seconds: 15));
      if(!mounted || _leaving) return;
      if(client.auth.currentUser?.id != uid) { _goBack(); return; }
      if(row == null || row['mac_address'] != widget.mac ||
          row['dns_url'] != widget.dnsUrl || row['username'] != widget.username ||
          row['password'] != widget.password || row['expire_date'] != widget.expireDate) {
        _goBack();
        return;
      }

      }
      final recovering = _licenseUnavailable;
      _licenseAge..reset()..start();
      setState(() { _authorized = true; _licenseUnavailable = false; });
      if (recovering && allItems.isEmpty && !loading && !_refreshing) {
        unawaited(_loadTab(tab));
      }
    } catch (_) {
      if (!mounted || _leaving) return;
      if (!_dateValid || Supabase.instance.client.auth.currentUser?.id != _sessionUid ||
          (_authorized && _licenseAge.elapsed >= const Duration(minutes: 2))) {
        _goBack();
        return;
      }
      setState(() {
        _licenseUnavailable = true;
        if (allItems.isEmpty) {
          loading = false;
          loadError = 'Licenca: ligacao temporariamente indisponivel';
        }
      });
    } finally { _checking = false; }
  }
  @override void dispose(){ _epgTimer?.cancel(); _epgGeneration++; _live.dispose(); _contentTimer?.cancel(); _licenseTimer?.cancel(); _zapTargetFocus.dispose(); _firstLiveFocus.dispose(); _lastLiveFocus.dispose(); scrollCtrl.dispose(); categoryCtrl.dispose(); _searchButtonFocus.dispose(); _homeFocus.dispose(); super.dispose(); }

  Future<http.Response> _getWithRetry(Uri endpoint, Duration timeout, bool Function() active) async {
    for (var attempt = 0; ; attempt++) {
      if (!active()) throw StateError('Pedido cancelado');
      final client = http.Client();
      try {
        final response = await client.get(endpoint, headers: apiHeaders).timeout(timeout);
        if (attempt >= 1 || !{408, 500, 502, 503, 504}.contains(response.statusCode)) return response;
      } on TimeoutException {
        if (attempt >= 1) rethrow;
      } on SocketException {
        if (attempt >= 1) rethrow;
      } on http.ClientException {
        if (attempt >= 1) rethrow;
      } finally {
        client.close();
      }
      await Future<void>.delayed(const Duration(seconds: 2));
    }
  }

  Future<void> _loadTab(String t, {bool background = false, bool force = false}) async {
    if (!_authorized || _licenseUnavailable || _leaving || !mounted) return;
    if (background && (_refreshing || loading || t != tab)) return;
    // Use HOME's snapshot only after the existing license check.
    // Background refresh and explicit retry still use the provider.
    final uid = Supabase.instance.client.auth.currentUser?.id;
    if (uid == null || uid != _sessionUid || !_dateValid) return;
    final cache = ContentCache.instance;
    cache.configure(identity: _identity.cacheIdentity, dns: widget.dnsUrl,
        username: widget.username, password: widget.password);
    final snapshot = !background && !force ? cache.get(t) : null;
    if (snapshot != null &&
        DateTime.now().difference(snapshot.updatedAt) < const Duration(minutes: 5)) {
      ++_loadGeneration;
      _refreshing = false;
      setState(() {
        tab = t; loading = false; selCat = 'all'; page = 0; query = '';
        _filteredCache = null;
        allItems = List.of(snapshot.items);
        categories = List.of(snapshot.categories);
        loadError = allItems.isEmpty ? 'API: lista de conteudos vazia' : '';
      });
      if (scrollCtrl.hasClients) scrollCtrl.jumpTo(0);
      return;
    }
    _refreshing = background;
    final generation = ++_loadGeneration;
    bool active() => mounted && !_leaving && generation == _loadGeneration &&
        _authorized && Supabase.instance.client.auth.currentUser?.id == _sessionUid;
    String stage = 'categorias';
    void fail(String message) {
      if (!active()) return;
      setState(() { loading = false; loadError = message; });
    }
    if (!background) setState(() {
      tab = t; loading = true;
      selCat = 'all'; page = 0; query = '';
      _filteredCache = null; allItems = []; categories = []; loadError = '';
    });
    try {
      String action = 'get_live_streams';
      String catAction = 'get_live_categories';
      if (t == 'vod') { action = 'get_vod_streams'; catAction = 'get_vod_categories'; }
      else if (t == 'series') { action = 'get_series'; catAction = 'get_series_categories'; }
      Uri endpoint(String action) => Uri.parse('$dnsApi/player_api.php').replace(queryParameters: {
        'username': widget.username, 'password': widget.password, 'action': action,
      });
      stage = 'conteudos';
      final itemRes = await _getWithRetry(endpoint(action), const Duration(seconds: 30), active);
      if (!active()) return;
      if (itemRes.statusCode != 200) {
        fail('Conteudos: HTTP ${itemRes.statusCode}'); return;
      }
      final decoded = jsonDecode(itemRes.body);
      if (decoded is! List || decoded.any((e) => e is! Map)) {
        fail('Conteudos: formato JSON inesperado'); return;
      }
      List cats = [];
      String warning = '';
      try {
        final catRes = await _getWithRetry(endpoint(catAction), const Duration(seconds: 20), active);
        if (!active()) return;
        if (catRes.statusCode != 200) {
          warning = 'Categorias: HTTP ${catRes.statusCode}';
        } else {
          final d = jsonDecode(catRes.body);
          if (d is List && d.every((e) => e is Map)) { cats = d; }
          else { warning = 'Categorias: formato JSON inesperado'; }
        }
      } catch (_) {
        warning = 'Categorias: falha de carregamento';
      }
      if (!active()) return;
      if (background && (_openingContent || ModalRoute.of(context)?.isCurrent != true)) return;
      if (background && warning.isNotEmpty) { fail(warning); return; }
      setState(() {
        _filteredCache = null; categories = cats; allItems = decoded; loading = false;
        if (background && selCat != 'all' && selCat != 'favorites' && selCat != 'recent' &&
            !cats.any((c) => c['category_id'].toString() == selCat)) {
          selCat = 'all'; page = 0;
        }
        if (background) {
          final count = filtered.length;
          page = page.clamp(0, count == 0 ? 0 : (count - 1) ~/ pageSize).toInt();
        }
        loadError = decoded.isEmpty ? 'API: lista de conteudos vazia${warning.isEmpty ? '' : ' | $warning'}' : warning;
      });
      if (!background && scrollCtrl.hasClients) scrollCtrl.jumpTo(0);
    } on TimeoutException { fail('$stage: tempo de espera excedido'); }
      on HandshakeException { fail('$stage: erro TLS/certificado'); }
      on SocketException { fail('$stage: erro de rede/DNS'); }
      on http.ClientException { fail('$stage: falha de comunicacao HTTP'); }
      on FormatException { fail('$stage: resposta ou endereco invalido'); }
      catch (_) { fail('$stage: erro inesperado'); }
      finally { if (generation == _loadGeneration) _refreshing = false; }
  }

  // Full-catalog positions and totals, independent of the current search/filter.
  // Cache by the actual list instance; each catalog reload replaces allItems.
  List? _numberedCatalog;
  String? _numberedTab;
  final Map<dynamic, int> _catalogChannelNumbers = Map<dynamic, int>.identity();
  final Map<String, int> _catalogCategoryTotals = {};
  final Map<String, int> _catalogFavoriteKeys = {};
  final Set<String> _catalogLiveIds = {};

  void _refreshCatalogCounts() {
    if (identical(_numberedCatalog, allItems) && _numberedTab == tab) return;
    _catalogChannelNumbers.clear();
    _catalogCategoryTotals.clear();
    _catalogFavoriteKeys.clear();
    _catalogLiveIds.clear();
    for (var index = 0; index < allItems.length; index++) {
      final item = allItems[index];
      final categoryId = (item['category_id'] ?? '').toString();
      _catalogCategoryTotals.update(categoryId, (count) => count + 1, ifAbsent: () => 1);
      _catalogFavoriteKeys.update(itemKey(item), (count) => count + 1, ifAbsent: () => 1);
      if (tab == 'live') {
        _catalogChannelNumbers[item] = index + 1;
        _catalogLiveIds.add(_liveId(item));
      }
    }
    _numberedCatalog = allItems;
    _numberedTab = tab;
  }

  int get _catalogFavoriteTotal => favorites.fold<int>(
    0, (total, key) => total + (_catalogFavoriteKeys[key] ?? 0),
  );

  int get _catalogRecentTotal =>
      _recentIds.where(_catalogLiveIds.contains).length;

  List? _filteredCache;
  List get filtered => _filteredCache ??= _filterItems();
  List _filterItems() {
    if (tab == 'live' && selCat == 'recent') {
      final byId = {for (final item in allItems) _liveId(item): item};
      return [for (final id in _recentIds)
        if (byId.containsKey(id) && (byId[id]['name'] ?? '').toString().toLowerCase().contains(query.toLowerCase())) byId[id]];
    }
    return allItems.where((e) {
    final categoryMatches = selCat == 'all' || (selCat == 'favorites' ? favorites.contains(itemKey(e)) : (e['category_id'] ?? '').toString() == selCat);
    return categoryMatches && (e['name'] ?? '').toString().toLowerCase().contains(query.toLowerCase());
  }).toList();
  }
  void resetScroll() { if (scrollCtrl.hasClients) scrollCtrl.jumpTo(0); }
  void _focusFirstLive() {
    if (!mounted || _leaving || tab != 'live' || loading || filtered.isEmpty) return;
    resetScroll();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || _leaving || _fullscreen || tab != 'live' || loading || filtered.isEmpty) return;
      if (_firstLiveFocus.context != null) _firstLiveFocus.requestFocus();
    });
    // Ensure a frame even when the list was already at offset zero.
    WidgetsBinding.instance.ensureVisualUpdate();
  }

  String _liveFavoriteLabel(bool saved) => switch (Localizations.localeOf(context).languageCode) {
    'pt' => saved ? 'Remover dos favoritos' : 'Adicionar aos favoritos',
    'es' => saved ? 'Quitar de favoritos' : 'Añadir a favoritos',
    'fr' => saved ? 'Retirer des favoris' : 'Ajouter aux favoris',
    'de' => saved ? 'Aus Favoriten entfernen' : 'Zu Favoriten hinzufügen',
    'it' => saved ? 'Rimuovi dai preferiti' : 'Aggiungi ai preferiti',
    'nl' => saved ? 'Verwijderen uit favorieten' : 'Toevoegen aan favorieten',
    _ => saved ? 'Remove from favorites' : 'Add to favorites',
  };

  Widget _liveFavoriteButton() {
    final item = _catchupChannel;
    if (item == null) return const SizedBox.shrink();
    final saved = favorites.contains(itemKey(item));
    return TextButton.icon(style: tvButtonStyle,
      onPressed: _contentAuthorized && !_switching && !_openingContent ? () => toggleFavorite(item) : null,
      icon: Icon(saved ? Icons.star : Icons.star_border),
      label: Text(_liveFavoriteLabel(saved)));
  }

  void selectCategory(String id) { setState(() { selCat = id; page = 0; _filteredCache = null; }); resetScroll(); }
  String _urlLive(dynamic it, {String? extension}){ final id=it['stream_id']??it['id']; return '$dnsVideo/live/${Uri.encodeComponent(widget.username)}/${Uri.encodeComponent(widget.password)}/$id.${extension ?? StreamSettings.instance.extension}'; }
  String _urlVod(dynamic it){ final id=it['stream_id']??it['id']; final ext = (it['container_extension'] ?? 'mp4').toString(); return '$dnsVideo/movie/${Uri.encodeComponent(widget.username)}/${Uri.encodeComponent(widget.password)}/$id.$ext'; }

  final GlobalKey _zapTargetKey = GlobalKey();
  final FocusNode _zapTargetFocus = FocusNode();
  String? _zapFocusKey;
  bool _openingContent = false;
  DateTime _returnedAt = DateTime.fromMillisecondsSinceEpoch(0);
  bool get _backProtected => _pinPending || _openingContent || DateTime.now().difference(_returnedAt).inMilliseconds < 700;

  Future<bool> _allowSeriesEpisode(BuildContext episodeContext, dynamic item) async {
    if (!_contentAuthorized || tab != 'series' || !episodeContext.mounted) return false;
    try {
      final parental = ParentalControl.instance;
      await parental.load();
      if (!_contentAuthorized || tab != 'series' || !episodeContext.mounted ||
          ModalRoute.of(episodeContext)?.isCurrent != true) return false;
      final id = (item['category_id'] ?? '').toString();
      final known = categories.any((c) => c['category_id'].toString() == id);
      if (parental.enabled && (!known || parental.blockedCategories.contains(parental.categoryKey('series', id)))) {
        if (await showPinDialog(episodeContext) == null) return false;
      }
      return _contentAuthorized && tab == 'series' && episodeContext.mounted &&
          ModalRoute.of(episodeContext)?.isCurrent == true;
    } catch (_) { return false; }
  }

  Future<void> _open(dynamic it) async {
    if(!_authorized || _licenseUnavailable || _leaving || _openingContent || ModalRoute.of(context)?.isCurrent != true) return;
    if (tab == 'live') { await _selectLive(it); return; }
    if (_switching || (tab != 'series' && !await _allowContent(it))) return;
    if (!_contentAuthorized || _switching || _openingContent) return;
    final previousFocus = FocusManager.instance.primaryFocus;
    _openingContent = true;
    try {
    if(tab=='series'){
      final series = Map<String, dynamic>.from(it as Map);
      final favoriteKey = itemKey(it);

      bool seriesAuthorized() =>
          _contentAuthorized && tab == 'series' && _openingContent;

      await Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => SeriesDetailsPage(
            series: series,
            dns: dnsVideo,
            username: widget.username,
            password: widget.password,
            isAuthorized: seriesAuthorized,
            isFavorite: () => favorites.contains(favoriteKey),
            onToggleFavorite: () async {
              if (!seriesAuthorized()) return;
              await toggleFavorite(it);
            },
            authorizeEpisode: (episodeContext) =>
                _allowSeriesEpisode(episodeContext, it),
          ),
        ),
      );
    } else if(tab=='vod'){
      final movie = Map<String, dynamic>.from(it as Map);
      final favoriteKey = itemKey(it);

      bool movieAuthorized() =>
          _contentAuthorized && tab == 'vod' && _openingContent;

      await Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => MovieDetailsPage(
            movie: movie,
            dns: dnsApi,
            username: widget.username,
            password: widget.password,
            isAuthorized: movieAuthorized,
            isFavorite: () => favorites.contains(favoriteKey),
            onToggleFavorite: () async {
              if (!movieAuthorized()) return;
              await toggleFavorite(it);
            },
            onWatch: (detailsContext) async {
              if (!movieAuthorized() ||
                  !detailsContext.mounted ||
                  ModalRoute.of(detailsContext)?.isCurrent != true) {
                return;
              }
              await Navigator.of(detailsContext).push(
                MaterialPageRoute<void>(
                  builder: (_) => PlayerPage(
                    title: (movie['name'] ?? 'Filme').toString(),
                    url: _urlVod(movie),
                    isAuthorized: movieAuthorized,
                    type: 'vod',
                  ),
                ),
              );
            },
          ),
        ),
      );
    }
    } finally {
      _openingContent = false;
      _returnedAt = DateTime.now();
      if (mounted && !_leaving && ModalRoute.of(context)?.isCurrent == true) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (!mounted || _leaving || ModalRoute.of(context)?.isCurrent != true) return;
          if (_zapFocusKey != null) {
            _zapFocusKey = null;
            final ctx = _zapTargetKey.currentContext;
            if (ctx != null) {
              _zapTargetFocus.requestFocus();
              Scrollable.ensureVisible(ctx);
            }
            return;
          }
          if (previousFocus?.context != null && previousFocus!.canRequestFocus) {
            previousFocus.requestFocus();
          }
        });
      }
    }
  }
  Future<void> _openSearch() async {
    if (_leaving || loading || ModalRoute.of(context)?.isCurrent != true) return;
    final section = tab;
    final l = AppLocalizations.of(context);
    final result = await showDialog<String>(context: context, barrierDismissible: false,
      builder: (_) => _TvSearchKeyboard(initial: query, title: l.search,
        confirm: l.search, cancel: l.back));
    if (!mounted || _leaving || tab != section || ModalRoute.of(context)?.isCurrent != true) return;
    _lastBack = DateTime.now();
    if (result != null) {
      setState(() { query = result.trim(); selCat = 'all'; page = 0; _filteredCache = null; });
      resetScroll();
    }
    _searchButtonFocus.requestFocus();
  }

  void _handleBack() {
    if (!mounted || _leaving || _backProtected || ModalRoute.of(context)?.isCurrent != true) return;
    final now = DateTime.now();
    if (now.difference(_lastBack).inMilliseconds < 450) return;
    _lastBack = now;
    if (_fullscreen) { _collapseLive(); return; }
    _returnHome();
  }

  Future<void> _returnHome() async {
    if (!mounted || _leaving || _backProtected || ModalRoute.of(context)?.isCurrent != true) return;
    if (!widget.fromHome || !Navigator.of(context).canPop()) {
      _goBack();
      return;
    }
    if (ModalRoute.of(context)?.isCurrent != true) return;
    _leaving = true;
    _authorized = false;
    _licenseTimer?.cancel();
    await _live.stop();
    if (mounted) Navigator.of(context).pop();
  }

  Future<void> _goBack() async {
    if (!mounted || _leaving) return;

    final canResume =
        tab == 'live' &&
        _selectedLiveId != null &&
        _sessionUid != null &&
        Supabase.instance.client.auth.currentUser?.id ==
            _sessionUid;

    final resumeIdentity =
        canResume ? _identity.cacheIdentity : null;

    final resumeChannelId =
        canResume ? _selectedLiveId : null;

    ContentCache.instance.clear();
    _leaving = true;
    _authorized = false;
    _licenseTimer?.cancel();

    await _live.stop();

    if (!mounted) return;

    Navigator.of(context).pushAndRemoveUntil(
      MaterialPageRoute(
        builder: (_) => WelcomePage(
          resumeIdentity: resumeIdentity,
          resumeChannelId: resumeChannelId,
          resumeDnsUrl: widget.dnsUrl,
        ),
      ),
      (_) => false,
    );
  }

  static const gold = Color(0xFFF0C778);
  static const background = Color(0xFF080808);
  static const panel = Color(0xFF171717);
  static const lineGold = Color(0xFFB48B4A);
  static const focusGold = Color(0xFFFFDF88);
  static const focusText = Color(0xFFFFE0A0);
  static const focusedPanel = Color(0xFF24211B);
  static const mutedText = Color(0xFFBFB8AA);
  static const selectedPanel = Color(0xFF2A261E);
  static const selectedBorder = Color(0xFFE8B95D);
  static bool _focused(Set<WidgetState> states) => states.contains(WidgetState.focused);
  static Color _buttonText(Set<WidgetState> states) =>
      states.contains(WidgetState.disabled) ? mutedText : _focused(states) ? focusText : gold;
  static final ButtonStyle tvButtonStyle = ButtonStyle(
    foregroundColor: WidgetStateProperty.resolveWith(_buttonText),
    iconColor: WidgetStateProperty.resolveWith(_buttonText),
    backgroundColor: WidgetStateProperty.resolveWith((states) => _focused(states) ? focusedPanel : panel),
    side: WidgetStateProperty.resolveWith((states) => BorderSide(
      color: states.contains(WidgetState.disabled) ? const Color(0xFF554A36) : _focused(states) ? focusGold : lineGold,
      width: _focused(states) ? 2.5 : 1,
    )),
    shape: WidgetStatePropertyAll(RoundedRectangleBorder(borderRadius: BorderRadius.circular(8))),
    overlayColor: const WidgetStatePropertyAll(Color(0x12F0C778)),
    surfaceTintColor: const WidgetStatePropertyAll(Colors.transparent),
  );
  static ButtonStyle _listButtonStyle(bool selected) => tvButtonStyle.copyWith(
    alignment: Alignment.centerLeft,
    backgroundColor: WidgetStateProperty.resolveWith((states) =>
        _focused(states) ? focusedPanel : selected ? selectedPanel : panel),
    side: WidgetStateProperty.resolveWith((states) => BorderSide(
      color: _focused(states) ? focusGold : selected ? selectedBorder : lineGold,
      width: _focused(states) ? 2.5 : selected ? 1.5 : 1,
    )),
  );

  Widget _goldScrollbar(ScrollController controller, Widget child) => ScrollbarTheme(
    data: const ScrollbarThemeData(
      thumbColor: WidgetStatePropertyAll(gold),
      trackColor: WidgetStatePropertyAll(focusedPanel),
    ),
    child: Scrollbar(controller: controller, thumbVisibility: true, child: child),
  );
  @override Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final size = MediaQuery.sizeOf(context);
    final compact = size.height < 500 || size.width < 850;
    final sidebarWidth = (size.width * 0.24).clamp(120.0, 250.0).toDouble();
    final items = filtered;
    _refreshCatalogCounts();
    final pages = items.isEmpty ? 1 : (items.length / pageSize).ceil();
    final current = page.clamp(0, pages - 1).toInt();
    final visible = tab == 'live'
        ? items
        : items.skip(current * pageSize).take(pageSize).toList();
    final allLabel = tab == 'live' ? l.allChannels : tab == 'vod' ? l.allMovies : l.allSeries;
    final section = tab == 'live' ? l.liveTv : tab == 'vod' ? l.movies : l.series;
    return PopScope(canPop: false, onPopInvoked: (didPop) { if (!didPop) _handleBack(); }, child: Scaffold(
      backgroundColor: background,
      body: SafeArea(top: !_fullscreen, bottom: !_fullscreen, left: !_fullscreen, right: !_fullscreen, child: Padding(padding: _fullscreen ? EdgeInsets.zero : const EdgeInsets.symmetric(horizontal: 12, vertical: 8), child: CallbackShortcuts(bindings: <ShortcutActivator, VoidCallback>{
        const SingleActivator(LogicalKeyboardKey.escape, includeRepeats: false): _handleBack,
        const SingleActivator(LogicalKeyboardKey.goBack, includeRepeats: false): _handleBack,
      }, child: Shortcuts(shortcuts: <ShortcutActivator, Intent>{
        const SingleActivator(LogicalKeyboardKey.select): const ActivateIntent(),
        const SingleActivator(LogicalKeyboardKey.gameButtonA): const ActivateIntent(),
      }, child: FocusTraversalGroup(child: Stack(fit: StackFit.expand, children: [
        Offstage(offstage: _fullscreen, child: ExcludeFocus(excluding: _fullscreen, child: Column(children: [
        SingleChildScrollView(scrollDirection: Axis.horizontal, child: Padding(padding: const EdgeInsets.all(4), child: Row(children: [
          TextButton.icon(style: tvButtonStyle, focusNode: _homeFocus, autofocus: true, onPressed: _returnHome, icon: const Icon(Icons.arrow_back), label: Text(l.home)),
          TextButton.icon(style: tvButtonStyle, onPressed: loading ? null : _retryLoad, icon: const Icon(Icons.refresh), label: Text(l.reload)),
          TextButton.icon(
            focusNode: _searchButtonFocus, style: tvButtonStyle,
            onPressed: loading ? null : _openSearch,
            icon: const Icon(Icons.search),
            label: ConstrainedBox(constraints: const BoxConstraints(maxWidth: 180),
              child: Text(query.isEmpty ? l.search : '${l.search}: $query', overflow: TextOverflow.ellipsis)),
          ),
          for (final entry in {'live': l.liveTv, 'vod': l.movies, 'series': l.series}.entries)
            ChoiceChip(
              label: Text(entry.value), selected: tab == entry.key,
              onSelected: loading || _switching ? null : (_) => _switchTab(entry.key),
              labelStyle: const TextStyle(color: gold),
              checkmarkColor: gold,
              color: WidgetStateProperty.resolveWith<Color?>((states) =>
                _focused(states) ? focusedPanel : states.contains(WidgetState.selected) ? selectedPanel : panel),
              side: WidgetStateBorderSide.resolveWith((states) => BorderSide(
                color: _focused(states) ? focusGold : states.contains(WidgetState.selected) ? selectedBorder : lineGold,
                width: _focused(states) ? 2.5 : 1,
              )),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
            ),
        ]))),
        Expanded(child: Row(children: [
          SizedBox(width: sidebarWidth, child: ColoredBox(color: panel, child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Padding(padding: EdgeInsets.all(compact ? 8 : 16), child: Text(l.categories.toUpperCase(), style: const TextStyle(color: gold, fontWeight: FontWeight.bold))),
            Expanded(child: _goldScrollbar(categoryCtrl, ListView(controller: categoryCtrl, children: [
              categoryTile('favorites', l.favorites, count: _catalogFavoriteTotal, icon: Icons.star),
              if (tab == 'live') categoryTile('recent', _recentLabel(context), count: _catalogRecentTotal, icon: Icons.history),
              categoryTile('all', allLabel, count: allItems.length),
              for (final c in categories) categoryTile(
                c['category_id'].toString(),
                (c['category_name'] ?? '').toString(),
                count: _catalogCategoryTotals[c['category_id'].toString()] ?? 0,
              ),
            ]))),
          ]))),
          Expanded(child: Column(children: [
            Padding(padding: EdgeInsets.all(compact ? 4 : 10), child: Text('$section · ${items.length}', style: const TextStyle(color: gold, fontSize: 18))),
            if (loadError.isNotEmpty) Padding(padding: const EdgeInsets.all(6), child: Text(loadError, textAlign: TextAlign.center, style: const TextStyle(color: Colors.orangeAccent))),
            Expanded(child: loading ? const Center(child: CircularProgressIndicator(color: gold)) : visible.isEmpty ? Center(child: Column(mainAxisSize: MainAxisSize.min, children: [Text(loadError.isEmpty ? '0' : l.error, style: const TextStyle(color: mutedText)), if (loadError.isNotEmpty) TextButton(style: tvButtonStyle, onPressed: _retryLoad, child: Text(l.retry))])) : _goldScrollbar(scrollCtrl, tab == 'live' ? ListView.builder(
              controller: scrollCtrl, itemExtent: 64, itemCount: visible.length,
              itemBuilder: (context, i) {
                final item = visible[i];
                final selected = _selectedLiveId == _liveId(item);
                final image = (item['stream_icon'] ?? '').toString();
                return Focus(
                  canRequestFocus: false,
                  skipTraversal: true,
                  onKeyEvent: (_, event) {
                    final key = event.logicalKey;
                    final wrapUp = i == 0 &&
                        key == LogicalKeyboardKey.arrowUp;
                    final wrapDown = i == visible.length - 1 &&
                        key == LogicalKeyboardKey.arrowDown;

                    if (!wrapUp && !wrapDown) {
                      return KeyEventResult.ignored;
                    }

                    if (event is KeyDownEvent ||
                        event is KeyRepeatEvent) {
                      _wrapLiveList(wrapUp, visible.length);
                    }

                    return KeyEventResult.handled;
                  },
                  child: Row(children: [
                  Expanded(child: TextButton(
                    focusNode: i == 0 ? _firstLiveFocus :
                        i == visible.length - 1 ? _lastLiveFocus : null,
                    style: _listButtonStyle(selected),
                    onPressed: _switching ? null : () => _selectLive(item),
                    child: Row(children: [
                      SizedBox(width: compact ? 36 : 42, child: FittedBox(
                        fit: BoxFit.scaleDown,
                        alignment: Alignment.centerRight,
                        child: Text((_catalogChannelNumbers[item] ?? '').toString(),
                          style: const TextStyle(color: gold, fontSize: 13, fontWeight: FontWeight.w600)),
                      )),
                      const SizedBox(width: 6),
                      SizedBox(width: 30, height: 30, child: image.startsWith('http') ? Image.network(image, fit: BoxFit.contain, errorBuilder: (_, __, ___) => const Icon(Icons.tv)) : const Icon(Icons.tv)),
                      const SizedBox(width: 6),
                      Expanded(child: Text((item['name'] ?? '').toString(), maxLines: 2, overflow: TextOverflow.ellipsis)),
                    ]),
                  )),
                ]));
              },
            ) : GridView.builder(
              controller: scrollCtrl, cacheExtent: _zapFocusKey != null ? 5000 : null, padding: const EdgeInsets.all(12), itemCount: visible.length,
              gridDelegate: SliverGridDelegateWithMaxCrossAxisExtent(
                maxCrossAxisExtent: tab == 'vod'
                    ? (compact ? 175 : 215)
                    : (compact ? 150 : 190),
                mainAxisExtent: tab == 'vod'
                    ? (compact ? 220 : 285)
                    : (compact ? (tab == 'live' ? 145 : 190) : (tab == 'live' ? 160 : 235)),
                crossAxisSpacing: 8,
                mainAxisSpacing: 8,
              ),
              itemBuilder: (context, i) {
                final item = visible[i];
                final image = (item['stream_icon'] ?? item['cover'] ?? '').toString();
                final name = (item['name'] ?? '').toString();
                return Card(color: panel, surfaceTintColor: Colors.transparent, child: Column(children: [
                  if (tab != 'vod')
                    Align(alignment: Alignment.topRight, child: IconButton(style: tvButtonStyle, visualDensity: VisualDensity.compact, tooltip: l.favorites, onPressed: () => toggleFavorite(item), icon: Icon(favorites.contains(itemKey(item)) ? Icons.star : Icons.star_border))),
                  Expanded(child: SizedBox(width: double.infinity, child: TextButton(key: _zapFocusKey == itemKey(item) ? _zapTargetKey : null, focusNode: _zapFocusKey == itemKey(item) ? _zapTargetFocus : null, onPressed: () => _open(item), style: tvButtonStyle, child: Column(children: [
                    Expanded(child: Padding(padding: const EdgeInsets.all(8), child: image.startsWith('http') ? Image.network(image, cacheWidth: tab == 'vod' ? 280 : 240, fit: BoxFit.contain, errorBuilder: (_, __, ___) => const Icon(Icons.tv)) : const Icon(Icons.tv))),
                    Text(name, maxLines: 2, overflow: TextOverflow.ellipsis, textAlign: TextAlign.center),
                  ])))),
                ]));
              },
            ))),
            if (tab != 'live')
              Padding(padding: const EdgeInsets.all(8), child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
              OutlinedButton(style: tvButtonStyle, onPressed: current > 0 ? () { setState(() => page = current - 1); resetScroll(); } : null, child: Text(l.previous)),
              Padding(padding: const EdgeInsets.symmetric(horizontal: 16), child: Text('${current + 1} / $pages', style: const TextStyle(color: mutedText))),
              OutlinedButton(style: tvButtonStyle, onPressed: current + 1 < pages ? () { setState(() => page = current + 1); resetScroll(); } : null, child: Text(l.next)),
            ])),
          ])),
          if (tab == 'live') Expanded(flex: 2, child: Padding(
            padding: const EdgeInsets.all(8), child: Column(children: [
              Expanded(child: Center(child: AspectRatio(aspectRatio: 16 / 9,
                child: _fullscreen ? const SizedBox.shrink() : _preview(),
              ))),
              ListenableBuilder(listenable: _live, builder: (context, _) => Text(_live.channelName,
                maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(color: gold))),
              Flexible(child: SingleChildScrollView(child: _epgPanel(context))),
              _liveFavoriteButton(),
              if (_catchup.supportsCatchup(_catchupChannel)) TextButton.icon(style: tvButtonStyle, onPressed: _openingContent ? null : _openCatchup, icon: const Icon(Icons.history), label: const Text('CATCH UP')),

            ]),
          )),
        ])),
       ]))),
       if (_fullscreen) ColoredBox(color: Colors.black, child: Focus(
         autofocus: true,
         onKeyEvent: (_, event) {
           final key = event.logicalKey;
           final up = key == LogicalKeyboardKey.arrowUp || key == LogicalKeyboardKey.channelUp;
           final down = key == LogicalKeyboardKey.arrowDown || key == LogicalKeyboardKey.channelDown;
           if (!up && !down) return KeyEventResult.ignored;
           if (event is KeyDownEvent) unawaited(_zapFullscreen(up ? -1 : 1));
           return KeyEventResult.handled;
         },
         child: _preview(),
       )),
       ]))))))));
  }
  Widget categoryTile(String id, String label, {required int count, IconData? icon}) => Padding(
    padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
    child: Focus(canRequestFocus: false, onKeyEvent: (_, event) {
      if (tab != 'live' || event.logicalKey != LogicalKeyboardKey.arrowRight) return KeyEventResult.ignored;
      if (event is KeyDownEvent) _focusFirstLive();
      return KeyEventResult.handled;
    }, child: TextButton(
      style: MediaQuery.sizeOf(context).width < 850
          ? _listButtonStyle(selCat == id).copyWith(
              padding: const WidgetStatePropertyAll(EdgeInsets.symmetric(horizontal: 6, vertical: 8)))
          : _listButtonStyle(selCat == id),
      onPressed: () => selectCategory(id),
      child: Row(children: [
        if (icon != null) ...[
          Icon(icon, size: MediaQuery.sizeOf(context).width < 850 ? 18 : 24),
          const SizedBox(width: 6),
        ],
        Expanded(child: Text(label, maxLines: 2, overflow: TextOverflow.ellipsis)),
        const SizedBox(width: 4),
        Text(count.toString(), maxLines: 1,
          style: const TextStyle(color: gold, fontSize: 12, fontWeight: FontWeight.w600)),
        const SizedBox(width: 4),
        SizedBox(width: 16, child: selCat == id ? const Icon(Icons.check, size: 16) : null),
      ]),
    )),
  );
}

class SeriesPage extends StatefulWidget{
  final String seriesId; final String title; final String dns; final String username; final String password;
  final Future<bool> Function(BuildContext) authorizeEpisode;
  const SeriesPage({super.key, required this.seriesId, required this.title, required this.dns, required this.username, required this.password, required this.authorizeEpisode});
  @override State<SeriesPage> createState()=> _SState();
}
class _SState extends State<SeriesPage>{
  List episodes=[]; bool loading=true; String err=''; int focusIdx=0; final FocusNode focusNode=FocusNode(); final ScrollController scrollCtrl=ScrollController();
  @override void initState(){ super.initState(); _load(); WidgetsBinding.instance.addPostFrameCallback((_) { if (mounted) focusNode.requestFocus(); }); }
  @override void dispose(){ focusNode.dispose(); scrollCtrl.dispose(); super.dispose(); }
  Future<void> _load() async{
    try{
      final url = '${widget.dns}/player_api.php?username=${Uri.encodeComponent(widget.username)}&password=${Uri.encodeComponent(widget.password)}&action=get_series_info&series_id=${widget.seriesId}';
      final res = await http.get(Uri.parse(url), headers: {'User-Agent':'Mozilla/5.0'}).timeout(const Duration(seconds:20));
      if(res.statusCode!=200) throw Exception('Status ${res.statusCode}');
      final data = jsonDecode(res.body); final eps = data['episodes'] as Map<String,dynamic>? ?? {};
      List all=[]; eps.forEach((season, list){ for(final ep in (list as List)){ all.add({...ep, 'season': season}); } });
      all.sort((a,b){ final sa = int.tryParse(a['season'].toString()) ?? 0; final sb = int.tryParse(b['season'].toString()) ?? 0; if(sa!=sb) return sa.compareTo(sb); final ea = int.tryParse(a['episode_num'].toString()) ?? 0; final eb = int.tryParse(b['episode_num'].toString()) ?? 0; return ea.compareTo(eb); });
      if(mounted) setState((){ episodes=all; loading=false; });
    }catch(e){ if(mounted) setState((){ err='Nao foi possivel carregar os episodios.'; loading=false; }); }
  }
  void _ensureVisible(){ WidgetsBinding.instance.addPostFrameCallback((_){ if(!mounted || !scrollCtrl.hasClients) return; const double itemH = 88; final double offset = focusIdx * itemH; final double viewH = scrollCtrl.position.viewportDimension; final double cur = scrollCtrl.offset; if(offset < cur) scrollCtrl.animateTo(offset, duration: const Duration(milliseconds:200), curve: Curves.easeOut); else if(offset + itemH > cur + viewH) scrollCtrl.animateTo((offset + itemH - viewH).clamp(0.0, scrollCtrl.position.maxScrollExtent).toDouble(), duration: const Duration(milliseconds:200), curve: Curves.easeOut); }); }
  KeyEventResult _onKey(FocusNode n, KeyEvent e){
    if(e is! KeyDownEvent && e is! KeyRepeatEvent) return KeyEventResult.ignored;
    if(e.logicalKey==LogicalKeyboardKey.goBack||e.logicalKey==LogicalKeyboardKey.escape){ if(e is KeyDownEvent && !_episodeBackProtected && ModalRoute.of(context)?.isCurrent == true) Navigator.pop(context); return KeyEventResult.handled; }
    if(e.logicalKey==LogicalKeyboardKey.arrowUp){ if(focusIdx>0){ setState(()=> focusIdx--); _ensureVisible(); } return KeyEventResult.handled; }
    if(e.logicalKey==LogicalKeyboardKey.arrowDown){ if(focusIdx<episodes.length-1){ setState(()=> focusIdx++); _ensureVisible(); } return KeyEventResult.handled; }
    if(e.logicalKey==LogicalKeyboardKey.select||e.logicalKey==LogicalKeyboardKey.enter||e.logicalKey==LogicalKeyboardKey.gameButtonA){ if(e is KeyDownEvent && episodes.isNotEmpty) _openEpisode(episodes[focusIdx]); return KeyEventResult.handled; }
    return KeyEventResult.ignored;
  }
  bool _openingEpisode = false;
  DateTime _episodeReturnedAt = DateTime.fromMillisecondsSinceEpoch(0);
  bool get _episodeBackProtected => _openingEpisode || DateTime.now().difference(_episodeReturnedAt).inMilliseconds < 700;
  Future<void> _openEpisode(dynamic ep) async {
    if (_openingEpisode || !mounted || ModalRoute.of(context)?.isCurrent != true) return;
    _openingEpisode = true;
    try {
    if (!await widget.authorizeEpisode(context) || !mounted || ModalRoute.of(context)?.isCurrent != true) return;
    final ext = (ep['container_extension'] ?? 'mkv').toString(); final epId = ep['id'];
    final url = '${widget.dns}/series/${Uri.encodeComponent(widget.username)}/${Uri.encodeComponent(widget.password)}/$epId.$ext';
    
    await Navigator.push(context, MaterialPageRoute(builder:(_)=> PlayerPage(title: '${widget.title} - T${ep['season']} E${ep['episode_num']}', url: url, type: 'series')));
    } finally {
      _openingEpisode = false;
      _episodeReturnedAt = DateTime.now();
      if (mounted && ModalRoute.of(context)?.isCurrent == true) {
        focusNode.requestFocus();
        _ensureVisible();
      }
    }
  }
  @override Widget build(BuildContext context){
    final l = AppLocalizations.of(context);
    return PopScope(canPop: false, onPopInvoked: (didPop) { if (!didPop && !_episodeBackProtected && ModalRoute.of(context)?.isCurrent == true) Navigator.of(context).pop(); }, child: Scaffold(backgroundColor: const Color(0xFF080808), appBar: AppBar(backgroundColor: const Color(0xFF080808), title: Text(widget.title, style: const TextStyle(color: Color(0xFFF0C778), fontSize:14)), leading: IconButton(icon: const Icon(Icons.arrow_back, color: Color(0xFFF0C778)), onPressed:()=> Navigator.pop(context))),
      body: loading? const Center(child: CircularProgressIndicator(color: Color(0xFFF0C778)))
      : err.isNotEmpty? Center(child: Column(mainAxisAlignment: MainAxisAlignment.center, children:[ Text(l.error, style: const TextStyle(color: Colors.red)), const SizedBox(height:12), ElevatedButton(style: _DState.tvButtonStyle, onPressed:()=> Navigator.pop(context), child: Text(l.back)) ]))
      : episodes.isEmpty? const Center(child: Text('0', style: TextStyle(color: Colors.white)))
      : Focus(focusNode: focusNode, autofocus:true, onKeyEvent:_onKey, child: Column(children:[
          Container(color: const Color(0xFF171717), padding: const EdgeInsets.all(10), child: Row(children:[ Text('${focusIdx+1} / ${episodes.length}', style: const TextStyle(color: Color(0xFFF0C778), fontWeight: FontWeight.bold))])),
          Expanded(child: ListView.builder(controller: scrollCtrl, padding: const EdgeInsets.all(12), itemCount: episodes.length, itemExtent: 88, itemBuilder:(ctx,i){
            final ep = episodes[i]; final ext = (ep['container_extension'] ?? 'mkv').toString(); final focused = i==focusIdx;
            return InkWell(canRequestFocus: false, onTap:(){ setState(()=> focusIdx=i); _openEpisode(ep); }, child: Container(margin: const EdgeInsets.only(bottom:8), padding: const EdgeInsets.all(12), decoration: BoxDecoration(color: focused? const Color(0xFF24211B): const Color(0xFF171717), borderRadius: BorderRadius.circular(8), border: Border.all(color: focused? const Color(0xFFFFDF88): const Color(0xFFB48B4A), width: focused?3:1)), child: Row(children:[
              Container(width:48, height:48, decoration: BoxDecoration(color: focused? const Color(0xFFF0C778): const Color(0xFF24211B), borderRadius: BorderRadius.circular(24)), child: Center(child: Text('${ep['episode_num']}', style: TextStyle(color: focused? Colors.black: const Color(0xFFF0C778), fontWeight: FontWeight.bold, fontSize:16)))),
              const SizedBox(width:12),
              Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children:[ Text('T${ep['season']} E${ep['episode_num']} - ${ep['title'] ?? '${ep['episode_num']}'}', maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(color: focused? const Color(0xFFFFE0A0): const Color(0xFFF0C778), fontWeight: FontWeight.bold)), Text('S${ep['season']} | $ext', style: const TextStyle(color: Color(0xFFBFB8AA), fontSize:11))])),
              const Icon(Icons.play_circle, color: Color(0xFFF0C778), size:32),
            ])));
          })),
        ])),
    ));
  }
}
// Integrated remote-control keyboard: no EditableText or Android IME.
class _TvSearchKeyboard extends StatefulWidget {
  final String initial, title, confirm, cancel;
  const _TvSearchKeyboard({required this.initial, required this.title,
    required this.confirm, required this.cancel});
  @override State<_TvSearchKeyboard> createState() => _TvSearchKeyboardState();
}
class _TvSearchKeyboardState extends State<_TvSearchKeyboard> {
  static const rows = <List<String>>[
    ['1','2','3','4','5','6','7','8','9','0'],
    ['Q','W','E','R','T','Y','U','I','O','P'],
    ['A','S','D','F','G','H','J','K','L','Ç'],
    ['Z','X','C','V','B','N','M','-','.','&'],
    ['⌫','␣','×','✓'],
  ];
  final FocusNode _focus = FocusNode();
  int r = 1, c = 0;
  late String value = widget.initial;
  bool _closing = false;
  @override void dispose() { _focus.dispose(); super.dispose(); }
  void _close([String? result]) {
    if (_closing) return;
    _closing = true;
    Navigator.of(context).pop(result);
  }
  void _activate(String key) {
    if (_closing) return;
    if (key == '✓') { _close(value); return; }
    setState(() {
      if (key == '×') { value = ''; }
      else if (key == '⌫') { if (value.isNotEmpty) value = String.fromCharCodes(value.runes.take(value.runes.length - 1)); }
      else { value += key == '␣' ? ' ' : key; }
    });
  }
  KeyEventResult _key(FocusNode node, KeyEvent event) {
    final k = event.logicalKey;
    if (k == LogicalKeyboardKey.escape || k == LogicalKeyboardKey.goBack) {
      if (event is KeyDownEvent) _close();
      return KeyEventResult.handled;
    }
    if (k == LogicalKeyboardKey.select || k == LogicalKeyboardKey.enter || k == LogicalKeyboardKey.gameButtonA || k == LogicalKeyboardKey.numpadEnter) {
      if (event is KeyDownEvent) _activate(rows[r][c]);
      return KeyEventResult.handled;
    }
    if (k == LogicalKeyboardKey.arrowLeft || k == LogicalKeyboardKey.arrowRight || k == LogicalKeyboardKey.arrowUp || k == LogicalKeyboardKey.arrowDown) {
      if (event is KeyDownEvent || event is KeyRepeatEvent) {
        setState(() {
          if (k == LogicalKeyboardKey.arrowLeft) c = (c - 1).clamp(0, rows[r].length - 1).toInt();
          if (k == LogicalKeyboardKey.arrowRight) c = (c + 1).clamp(0, rows[r].length - 1).toInt();
          if (k == LogicalKeyboardKey.arrowUp || k == LogicalKeyboardKey.arrowDown) {
            final old = rows[r].length;
            r = (r + (k == LogicalKeyboardKey.arrowUp ? -1 : 1)).clamp(0, rows.length - 1).toInt();
            c = ((c + 0.5) * rows[r].length / old).floor().clamp(0, rows[r].length - 1).toInt();
          }
        });
      }
      return KeyEventResult.handled;
    }
    return KeyEventResult.ignored;
  }
  @override Widget build(BuildContext context) {
    const gold = Color(0xFFF0C778);
    const lineGold = Color(0xFFB48B4A);
    const focusGold = Color(0xFFFFDF88);
    const focusText = Color(0xFFFFE0A0);
    return Dialog(backgroundColor: const Color(0xFF080808), insetPadding: const EdgeInsets.all(12),
      child: Focus(focusNode: _focus, autofocus: true, onKeyEvent: _key,
        child: SizedBox(width: 620, child: Padding(padding: const EdgeInsets.all(12),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Text(widget.title, style: const TextStyle(color: gold, fontSize: 18)),
            Padding(padding: const EdgeInsets.symmetric(vertical: 6), child: Text(value.isEmpty ? '…' : value, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 20, color: focusText))),
            for (int y = 0; y < rows.length; y++) Row(children: [
              for (int x = 0; x < rows[y].length; x++) Expanded(child: Padding(padding: const EdgeInsets.all(2), child: GestureDetector(
                onTap: () { setState(() { r = y; c = x; }); _activate(rows[y][x]); },
                child: Container(height: 34, alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: r == y && c == x ? const Color(0xFF24211B) : const Color(0xFF171717),
                    borderRadius: BorderRadius.circular(5),
                    border: Border.all(color: r == y && c == x ? focusGold : lineGold, width: r == y && c == x ? 2 : 1),
                  ),
                  child: Text(rows[y][x] == '✓' ? widget.confirm : rows[y][x], maxLines: 1, overflow: TextOverflow.ellipsis,
                    style: TextStyle(color: r == y && c == x ? focusText : gold, fontWeight: FontWeight.bold))),
              ))),
            ]),
            GestureDetector(onTap: () => _close(), child: Padding(padding: const EdgeInsets.only(top: 6), child: Text('BACK · ${widget.cancel}', style: const TextStyle(color: gold)))),
          ]),
        )),
      ),
    );
  }
}
