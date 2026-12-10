// epg_service.dart - BUILD 244 ANDROID
// TVAllstream - Electronic Programme Guide.

import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;

class EpgProgramme {
  final String title;
  final String description;
  final DateTime start;
  final DateTime end;
  final bool hasArchive;

  const EpgProgramme({
    required this.title,
    required this.description,
    required this.start,
    required this.end,
    this.hasArchive = false,
  });

  bool isCurrentAt(DateTime now) {
    return !now.isBefore(start) && now.isBefore(end);
  }

  double progressAt(DateTime now) {
    final total = end.difference(start).inMilliseconds;

    if (total <= 0) return 0.0;

    final elapsed =
        now.difference(start).inMilliseconds;

    return (elapsed / total)
        .clamp(0.0, 1.0)
        .toDouble();
  }

  double get progress => progressAt(DateTime.now());

  bool get isCurrent => isCurrentAt(DateTime.now());

  bool get isFinished =>
      !DateTime.now().isBefore(end);
}

class EpgResult {
  final List<EpgProgramme> programmes;
  final bool available;

  const EpgResult({
    this.programmes = const [],
    this.available = false,
  });

  EpgProgramme? get current {
    final now = DateTime.now();

    for (final programme in programmes) {
      if (programme.isCurrentAt(now)) {
        return programme;
      }
    }

    return null;
  }

  EpgProgramme? get next {
    final now = DateTime.now();

    for (final programme in programmes) {
      if (programme.start.isAfter(now)) {
        return programme;
      }
    }

    return null;
  }

  List<EpgProgramme> get archive {
    return programmes
        .where(
          (programme) =>
              programme.hasArchive &&
              programme.isFinished,
        )
        .toList(growable: false);
  }
}

class EpgService {
  const EpgService();

  static const unavailable = EpgResult();

  // Xtream-compatible APIs commonly encode EPG
  // titles and descriptions using Base64.
  String _decodeText(dynamic value) {
    final text = (value ?? '').toString().trim();

    if (text.isEmpty) return '';

    try {
      final normalized = base64.normalize(text);

      final decoded = utf8.decode(
        base64.decode(normalized),
      );

      if (decoded.trim().isEmpty ||
          RegExp(
            r'[\x00-\x08\x0B\x0C\x0E-\x1F\x7F]',
          ).hasMatch(decoded)) {
        return text;
      }

      return decoded.trim();
    } catch (_) {
      return text;
    }
  }

  DateTime? _parseTimestamp(dynamic value) {
    final seconds = int.tryParse(
      (value ?? '').toString(),
    );

    if (seconds == null ||
        seconds <= 0 ||
        seconds > 253402300799) {
      return null;
    }

    try {
      return DateTime.fromMillisecondsSinceEpoch(
        seconds * 1000,
        isUtc: true,
      ).toLocal();
    } catch (_) {
      return null;
    }
  }

  DateTime? _parseDate(dynamic value) {
    final text = (value ?? '').toString().trim();

    if (text.isEmpty) return null;

    return DateTime.tryParse(text)?.toLocal();
  }

  bool _asBool(dynamic value) {
    final text =
        (value ?? '').toString().toLowerCase();

    return value == true ||
        text == '1' ||
        text == 'true';
  }

  Uri? _endpoint({
    required String dns,
    required String username,
    required String password,
    required String streamId,
    required String action,
    int? limit,
  }) {
    var server = dns.trim();

    if (server.isEmpty ||
        username.isEmpty ||
        password.isEmpty ||
        streamId.trim().isEmpty) {
      return null;
    }

    if (!server.startsWith('http://') &&
        !server.startsWith('https://')) {
      server = 'https://$server';
    }

    final base = Uri.tryParse(server);

    if (base == null ||
        !['http', 'https'].contains(base.scheme) ||
        base.host.isEmpty ||
        base.userInfo.isNotEmpty ||
        base.hasQuery ||
        base.hasFragment) {
      return null;
    }

    final path = base.path.replaceFirst(
      RegExp(r'/+$'),
      '',
    );

    return base.replace(
      path: '$path/player_api.php',
      queryParameters: {
        'username': username,
        'password': password,
        'action': action,
        'stream_id': streamId,
        if (limit != null)
          'limit': limit.toString(),
      },
    );
  }

  Future<EpgResult> getShortEpg({
    required String dns,
    required String username,
    required String password,
    required String streamId,
    int limit = 10,
  }) {
    return _load(
      dns: dns,
      username: username,
      password: password,
      streamId: streamId,
      action: 'get_short_epg',
      limit: limit.clamp(1, 50).toInt(),
    );
  }

  Future<EpgResult> getFullEpg({
    required String dns,
    required String username,
    required String password,
    required String streamId,
  }) {
    return _load(
      dns: dns,
      username: username,
      password: password,
      streamId: streamId,
      action: 'get_simple_data_table',
    );
  }

  Future<EpgResult> _load({
    required String dns,
    required String username,
    required String password,
    required String streamId,
    required String action,
    int? limit,
  }) async {
    final endpoint = _endpoint(
      dns: dns,
      username: username,
      password: password,
      streamId: streamId,
      action: action,
      limit: limit,
    );

    if (endpoint == null) {
      return unavailable;
    }

    final client = http.Client();

    try {
      final request = http.Request(
        'GET',
        endpoint,
      )
        ..followRedirects = false
        ..headers.addAll({
          'User-Agent': 'Mozilla/5.0',
          'Accept': 'application/json',
        });

      final response = await client
          .send(request)
          .timeout(const Duration(seconds: 15));

      if (response.statusCode != 200) {
        return unavailable;
      }

      final body = await response.stream
          .bytesToString()
          .timeout(const Duration(seconds: 15));

      final decoded = jsonDecode(body);

      if (decoded is! Map ||
          decoded['epg_listings'] is! List) {
        return unavailable;
      }

      final listings = decoded['epg_listings'] as List;

      final programmes = <EpgProgramme>[];
      final seen = <String>{};

      for (final entry in listings) {
        if (entry is! Map) continue;

        final start =
            _parseTimestamp(entry['start_timestamp']) ??
            _parseDate(entry['start']);

        final end =
            _parseTimestamp(entry['stop_timestamp']) ??
            _parseTimestamp(entry['end_timestamp']) ??
            _parseDate(entry['end']) ??
            _parseDate(entry['stop']);

        if (start == null ||
            end == null ||
            !end.isAfter(start)) {
          continue;
        }

        final title = _decodeText(entry['title']);

        if (title.isEmpty) continue;

        final key =
            '${start.millisecondsSinceEpoch}_'
            '${end.millisecondsSinceEpoch}_$title';

        if (!seen.add(key)) continue;

        programmes.add(
          EpgProgramme(
            title: title,
            description: _decodeText(
              entry['description'],
            ),
            start: start,
            end: end,
            hasArchive: _asBool(
              entry['has_archive'],
            ),
          ),
        );
      }

      programmes.sort(
        (a, b) => a.start.compareTo(b.start),
      );

      return EpgResult(
        programmes:
            List<EpgProgramme>.unmodifiable(programmes),
        available: programmes.isNotEmpty,
      );
    } catch (_) {
      // EPG failures must never interrupt playback.
      // Never expose URLs or credentials.
      return unavailable;
    } finally {
      client.close();
    }
  }
}
