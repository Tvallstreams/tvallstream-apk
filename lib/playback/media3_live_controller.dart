import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:video_player/video_player.dart';

import '../player_page.dart';
import 'media3_engine.dart';
import 'playback_state.dart';
import 'recovery_policy.dart';

class Media3LiveController extends ChangeNotifier {
  Media3LiveController({
    required this.isAuthorized,
    this.onChannelReady,
  }) {
    _watchdog = Timer.periodic(
      RecoveryPolicy.watchdogInterval,
      (_) => _watch(),
    );
  }

  final bool Function() isAuthorized;
  final FutureOr<void> Function(LiveChannel)? onChannelReady;

  final Media3Engine _engine = Media3Engine();

  PlaybackState _state = PlaybackState.idle;
  LiveChannel? _channel;
  VideoPlayerController? _attached;

  Timer? _watchdog;
  Timer? _retryTimer;

  final Stopwatch _progress = Stopwatch();
  final Stopwatch _stable = Stopwatch();

  Duration _lastPosition = Duration.zero;

  int _generation = 0;
  int _attempts = 0;

  bool _disposed = false;
  bool _announced = false;

  List<Uri> _urls = [];

  PlaybackState get state => _state;
  VideoPlayerController? get controller => _attached;
  LiveChannel? get channel => _channel;

  String get channelName => _channel?.title ?? '';
  bool get hasChannel => _channel != null;
  bool get loading => _state == PlaybackState.opening;
  bool get recovering => _state == PlaybackState.recovering;
  bool get buffering => _state == PlaybackState.buffering;
  bool get playing => _state == PlaybackState.playing;
  bool get failed => _state == PlaybackState.failed;
  bool get releaseUncertain => _engine.releaseUncertain;

  String? get error => failed ? 'PLAYBACK_UNAVAILABLE' : null;

  bool _authorized() {
    try {
      return !_disposed && isAuthorized();
    } catch (_) {
      return false;
    }
  }

  bool _current(int generation) {
    return !_disposed && generation == _generation;
  }

  void _setState(PlaybackState state) {
    if (_disposed) return;
    _state = state;
    notifyListeners();
  }

  List<Uri> _channelUrls(LiveChannel channel) {
    final result = <Uri>[];

    for (final raw in <String?>[channel.url, channel.urlAlt]) {
      if (raw == null || raw.trim().isEmpty) continue;

      final uri = Uri.tryParse(raw.trim());

      if (uri != null &&
          (uri.scheme == 'http' || uri.scheme == 'https') &&
          uri.host.isNotEmpty &&
          !result.contains(uri)) {
        result.add(uri);
      }
    }

    return result;
  }

  Future<void> playChannel(LiveChannel channel) async {
    if (!_authorized()) {
      await _stop(PlaybackState.unauthorized);
      return;
    }

    final generation = ++_generation;

    _retryTimer?.cancel();
    _attempts = 0;
    _announced = false;

    _channel = channel;
    _urls = _channelUrls(channel);
    _attached = null;

    _progress.reset();
    _stable.stop();
    _stable.reset();

    _setState(PlaybackState.opening);

    await _open(generation);
  }

  Future<void> _open(int generation) async {
    if (!_current(generation)) return;

    if (!_authorized()) {
      await _stop(PlaybackState.unauthorized);
      return;
    }

    if (_urls.isEmpty) {
      try {
        await _engine.close();
      } catch (_) {}

      if (_current(generation)) {
        _setState(PlaybackState.failed);
      }
      return;
    }

    try {
      final uri = _urls[_attempts % _urls.length];

      await _engine.open(
        uri,
        isAuthorized: () =>
            _current(generation) && _authorized(),
      );

      if (!_current(generation)) return;

      if (!_authorized()) {
        await _stop(PlaybackState.unauthorized);
        return;
      }

      final player = _engine.controller;

      if (player == null || !player.value.isInitialized) {
        throw StateError('PLAYER_NOT_READY');
      }

      _attached = player;
      _lastPosition = player.value.position;

      _progress
        ..reset()
        ..start();

      _stable
        ..stop()
        ..reset();

      _setState(
        player.value.isPlaying && !player.value.isBuffering
            ? PlaybackState.playing
            : PlaybackState.buffering,
      );

      final selected = _channel;

      if (_current(generation) &&
          !_announced &&
          selected != null) {
        _announced = true;

        try {
          await onChannelReady?.call(selected);
        } catch (_) {
          debugPrint('[TVAllstream][MEDIA3] CALLBACK_FAILED');
        }
      }
    } catch (_) {
      if (_current(generation)) {
        await _recover(generation);
      }
    }
  }

  void _watch() {
    if (_disposed) return;

    if (_channel != null && !_authorized()) {
      unawaited(_stop(PlaybackState.unauthorized));
      return;
    }

    final player = _attached;
    if (player == null) return;

    final value = player.value;

    if (value.hasError) {
      unawaited(_recover(_generation));
      return;
    }

    final advancing = value.position != _lastPosition;

    if (advancing) {
      _lastPosition = value.position;
      _progress.reset();
    }

    if (advancing && value.isPlaying && !value.isBuffering) {
      if (!_stable.isRunning) {
        _stable.start();
      }

      if (_stable.elapsed >= RecoveryPolicy.stablePeriod) {
        _attempts = 0;
      }
    } else {
      _stable
        ..stop()
        ..reset();
    }

    if (_progress.elapsed >= RecoveryPolicy.stallTimeout) {
      debugPrint('[TVAllstream][MEDIA3] STALL_DETECTED');
      unawaited(_recover(_generation));
      return;
    }

    final next = value.isBuffering || !value.isPlaying
        ? PlaybackState.buffering
        : PlaybackState.playing;

    if (_state != next) {
      _setState(next);
    }
  }

  Future<void> _recover(int generation) async {
    if (!_current(generation)) return;

    if (!_authorized()) {
      await _stop(PlaybackState.unauthorized);
      return;
    }

    _retryTimer?.cancel();
    _attached = null;

    _progress.stop();
    _stable
      ..stop()
      ..reset();

    final closing = _engine.close();

    _setState(PlaybackState.recovering);

    try {
      await closing;
    } catch (_) {
      if (_current(generation)) {
        _setState(PlaybackState.failed);
      }
      return;
    }

    if (!_current(generation)) return;

    if (!_authorized()) {
      await _stop(PlaybackState.unauthorized);
      return;
    }

    if (_attempts >= RecoveryPolicy.maxAttempts) {
      _setState(PlaybackState.failed);
      return;
    }

    final delay = RecoveryPolicy.retryDelays[_attempts];
    _attempts++;

    debugPrint('[TVAllstream][MEDIA3] RETRY $_attempts');

    _retryTimer = Timer(delay, () {
      if (_current(generation)) {
        unawaited(_open(generation));
      }
    });
  }

  Future<void> retry() async {
    final selected = _channel;

    if (selected != null && failed) {
      await playChannel(selected);
    }
  }

  Future<void> stop() => _stop(PlaybackState.idle);

  Future<void> _stop(PlaybackState state) async {
    ++_generation;

    _retryTimer?.cancel();
    _attached = null;
    _channel = null;
    _urls = [];

    _progress.stop();
    _stable.stop();

    final closing = _engine.close();

    _setState(state);

    try {
      await closing;
    } catch (_) {
      debugPrint('[TVAllstream][MEDIA3] CLOSE_FAILED');
    }
  }

  @override
  void dispose() {
    if (_disposed) return;

    _disposed = true;
    ++_generation;

    _watchdog?.cancel();
    _retryTimer?.cancel();

    _attached = null;
    _progress.stop();
    _stable.stop();

    unawaited(
      _engine.close().catchError((Object _) {
        debugPrint('[TVAllstream][MEDIA3] DISPOSE_FAILED');
      }),
    );

    super.dispose();
  }
}