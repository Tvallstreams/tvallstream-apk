// content_cache.dart - BUILD 244 ANDROID
// TVAllstream - Shared content cache.

import 'dart:async';
import 'dart:convert';
import 'package:http/http.dart' as http;

enum ContentRefreshStatus {
  waiting,
  loading,
  completed,
  failed,
}

class ContentSnapshot {
  final List<Map<String, dynamic>> items;
  final List<Map<String, dynamic>> categories;
  final DateTime updatedAt;

  const ContentSnapshot({
    required this.items,
    required this.categories,
    required this.updatedAt,
  });
}

class ContentCache {
  ContentCache._();

  static final ContentCache instance = ContentCache._();

  static const sections = <String>[
    'live',
    'vod',
    'series',
  ];

  final Map<String, ContentSnapshot> _cache = {};

  String? _identity;
  String? _dns;
  String? _username;
  String? _password;

  int _generation = 0;
  bool _refreshing = false;

  bool get refreshing => _refreshing;

  void configure({
    required String identity,
    required String dns,
    required String username,
    required String password,
  }) {
    if (_identity == identity &&
        _dns == dns &&
        _username == username &&
        _password == password) {
      return;
    }

    clear();

    _identity = identity;
    _dns = dns;
    _username = username;
    _password = password;
  }

  void clear() {
    _generation++;
    _cache.clear();

    _identity = null;
    _dns = null;
    _username = null;
    _password = null;

    _refreshing = false;
  }

  ContentSnapshot? get(String section) {
    return _cache[section];
  }

  bool hasContent(String section) {
    return _cache.containsKey(section);
  }

  Uri _endpoint(String action) {
    var dns = (_dns ?? '').trim();

    if (!dns.startsWith('http://') &&
        !dns.startsWith('https://')) {
      dns = 'https://$dns';
    }

    final base = Uri.parse(dns);

    if (!['http', 'https'].contains(base.scheme) ||
        base.host.isEmpty ||
        base.userInfo.isNotEmpty ||
        base.hasQuery ||
        base.hasFragment) {
      throw const FormatException('Invalid server');
    }

    final path = base.path.replaceFirst(
      RegExp(r'/+$'),
      '',
    );

    return base.replace(
      path: '$path/player_api.php',
      queryParameters: {
        'username': _username ?? '',
        'password': _password ?? '',
        'action': action,
      },
    );
  }

  Future<List<Map<String, dynamic>>> _download(
    String action,
    int generation,
    bool Function() authorized,
  ) async {
    for (int attempt = 0; attempt < 2; attempt++) {
      if (generation != _generation ||
          !authorized()) {
        throw StateError('Refresh cancelled');
      }

      final client = http.Client();

      try {
        final request = http.Request(
          'GET',
          _endpoint(action),
        )
          ..followRedirects = false
          ..headers.addAll({
            'User-Agent': 'Mozilla/5.0',
            'Accept': 'application/json',
          });

        final response = await client
            .send(request)
            .timeout(const Duration(seconds: 30));

        if (response.statusCode != 200) {
          throw StateError('Content unavailable');
        }

        final body = await response.stream
            .bytesToString()
            .timeout(const Duration(seconds: 30));

        if (generation != _generation ||
            !authorized()) {
          throw StateError('Refresh cancelled');
        }

        final decoded = jsonDecode(body);

        if (decoded is! List ||
            decoded.any((item) => item is! Map)) {
          throw const FormatException(
            'Invalid content response',
          );
        }

        return List<Map<String, dynamic>>.unmodifiable(
          decoded.map(
            (item) => Map<String, dynamic>.unmodifiable(
              Map<String, dynamic>.from(item as Map),
            ),
          ),
        );
      } catch (_) {
        if (attempt == 1 ||
            generation != _generation ||
            !authorized()) {
          rethrow;
        }
      } finally {
        client.close();
      }

      await Future<void>.delayed(
        const Duration(seconds: 2),
      );
    }

    throw StateError('Content unavailable');
  }

  Future<ContentSnapshot> _loadSection(
    String section,
    int generation,
    bool Function() authorized,
  ) async {
    final String itemAction;
    final String categoryAction;

    switch (section) {
      case 'live':
        itemAction = 'get_live_streams';
        categoryAction = 'get_live_categories';
        break;

      case 'vod':
        itemAction = 'get_vod_streams';
        categoryAction = 'get_vod_categories';
        break;

      case 'series':
        itemAction = 'get_series';
        categoryAction = 'get_series_categories';
        break;

      default:
        throw ArgumentError('Invalid section');
    }

    final items = await _download(
      itemAction,
      generation,
      authorized,
    );

    final categories = await _download(
      categoryAction,
      generation,
      authorized,
    );

    if (generation != _generation ||
        !authorized()) {
      throw StateError('Refresh cancelled');
    }

    return ContentSnapshot(
      items: items,
      categories: categories,
      updatedAt: DateTime.now(),
    );
  }

  Future<bool> refreshAll({
    required bool Function() authorized,
    required void Function(
      String section,
      ContentRefreshStatus status,
    ) onProgress,
  }) async {
    if (_refreshing ||
        _identity == null ||
        (_dns ?? '').isEmpty ||
        (_username ?? '').isEmpty ||
        (_password ?? '').isEmpty ||
        !authorized()) {
      return false;
    }

    _refreshing = true;

    final generation = _generation;
    bool success = true;

    bool current() =>
        generation == _generation &&
        authorized();

    try {
      for (final section in sections) {
        if (!current()) return false;

        onProgress(
          section,
          ContentRefreshStatus.waiting,
        );
      }

      for (final section in sections) {
        if (!current()) return false;

        onProgress(
          section,
          ContentRefreshStatus.loading,
        );

        try {
          final snapshot = await _loadSection(
            section,
            generation,
            authorized,
          );

          if (!current()) return false;

          // Replace only after a successful download.
          _cache[section] = snapshot;

          onProgress(
            section,
            ContentRefreshStatus.completed,
          );
        } catch (_) {
          if (!current()) return false;

          success = false;

          // Keep previously loaded content.
          onProgress(
            section,
            ContentRefreshStatus.failed,
          );
        }
      }

      return success && current();
    } finally {
      if (generation == _generation) {
        _refreshing = false;
      }
    }
  }
}
