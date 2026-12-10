// catchup_service.dart - BUILD 244 ANDROID
// TVAllstream - Catch Up playback service.

import 'package:intl/intl.dart';

import 'epg_service.dart';

class CatchupService {
  const CatchupService();

  final EpgService _epg = const EpgService();

  int archiveDays(dynamic channel) {
    if (channel is! Map) return 0;

    final enabled = channel['tv_archive']
        ?.toString()
        .trim()
        .toLowerCase();

    if (enabled != '1' && enabled != 'true') {
      return 0;
    }

    final days = int.tryParse(
      (channel['tv_archive_duration'] ?? '')
          .toString(),
    );

    if (days == null || days <= 0) {
      return 0;
    }

    return days;
  }

  bool supportsCatchup(dynamic channel) {
    return archiveDays(channel) > 0;
  }

  String streamId(dynamic channel) {
    if (channel is! Map) return '';

    return (
      channel['stream_id'] ??
      channel['id'] ??
      ''
    ).toString().trim();
  }

  bool isAvailable({
    required EpgProgramme programme,
    required int days,
    DateTime? now,
  }) {
    if (days <= 0 || !programme.hasArchive) {
      return false;
    }

    final current = now ?? DateTime.now();

    if (!programme.end.isAfter(programme.start)) {
      return false;
    }

    if (programme.end.isAfter(current)) {
      return false;
    }

    final oldest = current.subtract(
      Duration(days: days),
    );

    return !programme.start.isBefore(oldest);
  }

  Future<List<EpgProgramme>> loadArchive({
    required String dns,
    required String username,
    required String password,
    required dynamic channel,
  }) async {
    final days = archiveDays(channel);
    final id = streamId(channel);

    if (days <= 0 || id.isEmpty) {
      return const <EpgProgramme>[];
    }

    final result = await _epg.getFullEpg(
      dns: dns,
      username: username,
      password: password,
      streamId: id,
    );

    if (!result.available) {
      return const <EpgProgramme>[];
    }

    final now = DateTime.now();

    final programmes = result.programmes
        .where(
          (programme) => isAvailable(
            programme: programme,
            days: days,
            now: now,
          ),
        )
        .toList();

    // Most recent programmes first.
    programmes.sort(
      (a, b) => b.start.compareTo(a.start),
    );

    return List<EpgProgramme>.unmodifiable(
      programmes,
    );
  }

  Map<DateTime, List<EpgProgramme>> groupByDate(
    List<EpgProgramme> programmes,
  ) {
    final groups =
        <DateTime, List<EpgProgramme>>{};

    for (final programme in programmes) {
      final local = programme.start.toLocal();

      final day = DateTime(
        local.year,
        local.month,
        local.day,
      );

      groups.putIfAbsent(
        day,
        () => <EpgProgramme>[],
      ).add(programme);
    }

    return groups;
  }

  Uri? buildPlaybackUri({
    required String dns,
    required String username,
    required String password,
    required dynamic channel,
    required EpgProgramme programme,
    required Duration serverUtcOffset,
    String extension = 'ts',
  }) {
    final days = archiveDays(channel);
    final id = streamId(channel);

    if (!isAvailable(
      programme: programme,
      days: days,
    )) {
      return null;
    }

    if (username.isEmpty ||
        password.isEmpty ||
        !RegExp(r'^[0-9]+$').hasMatch(id)) {
      return null;
    }

    if (!['ts', 'm3u8'].contains(extension)) {
      return null;
    }

    var server = dns.trim();

    if (server.isEmpty) return null;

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

    final seconds = programme.end
        .difference(programme.start)
        .inSeconds;

    if (seconds <= 0) return null;

    final minutes = (seconds / 60).ceil();

    // Convert programme time to the provider's
    // confirmed UTC offset for this programme.
    final serverTime = programme.start
        .toUtc()
        .add(serverUtcOffset);

    final start = DateFormat(
      'yyyy-MM-dd:HH-mm',
      'en_US',
    ).format(serverTime);

    final prefix = base.pathSegments
        .where((segment) => segment.isNotEmpty)
        .toList();

    return base.replace(
      pathSegments: [
        ...prefix,
        'timeshift',
        username,
        password,
        minutes.toString(),
        start,
        '$id.$extension',
      ],
    );
  }
}
