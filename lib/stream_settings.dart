// stream_settings.dart - BUILD 245 ANDROID
// TVAllstream - LIVE stream format preferences.

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

enum LiveStreamFormat {
  mpegTs,
  hls,
}

class StreamSettings extends ChangeNotifier {
  StreamSettings._();

  static final StreamSettings instance = StreamSettings._();

  static const String _storageKey =
      'tvallstream_live_stream_format_v1';

  LiveStreamFormat _format = LiveStreamFormat.mpegTs;

  LiveStreamFormat get format => _format;

  bool get isHls => _format == LiveStreamFormat.hls;

  String get extension => isHls ? 'm3u8' : 'ts';

  String get alternativeExtension => isHls ? 'ts' : 'm3u8';

  String get label => isHls ? 'HLS (.m3u8)' : 'MPEG-TS (.ts)';

  Future<void> load() async {
    final prefs = await SharedPreferences.getInstance();

    final saved = prefs.getString(_storageKey);

    final next = saved == 'hls'
        ? LiveStreamFormat.hls
        : LiveStreamFormat.mpegTs;

    if (_format != next) {
      _format = next;
      notifyListeners();
    }
  }

  Future<void> setFormat(LiveStreamFormat value) async {
    final prefs = await SharedPreferences.getInstance();

    final saved = await prefs.setString(
      _storageKey,
      value == LiveStreamFormat.hls ? 'hls' : 'mpegts',
    );

    if (!saved) {
      throw StateError('Unable to save stream format.');
    }

    if (_format != value) {
      _format = value;
      notifyListeners();
    }
  }
}
