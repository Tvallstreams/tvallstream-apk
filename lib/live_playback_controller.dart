// live_playback_controller.dart - BUILD 244 ANDROID
// TVAllstream - Integrated LIVE TV playback controller.

import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:media_kit/media_kit.dart';
import 'package:media_kit_video/media_kit_video.dart';
import 'player_page.dart';

class LivePlaybackController extends ChangeNotifier {
  LivePlaybackController({
    required this.isAuthorized,
    this.onChannelReady,
  }) {
    _watchdog = Timer.periodic(
      const Duration(seconds: 1),
      (_) => _watchPlayback(),
    );
  }

  final bool Function() isAuthorized;
  final void Function(LiveChannel channel)? onChannelReady;

  Player? _player;
  VideoController? _controller;
  LiveChannel? _channel;

  final List<StreamSubscription<dynamic>> _subscriptions = [];

  Future<void> _queue = Future<void>.value();

  Timer? _watchdog;
  Timer? _reconnectTimer;

  bool _disposed = false;
  bool _loading = false;
  bool _failed = false;
  bool _playing = false;
  bool _paused = false;

  int _generation = 0;
  int _reconnectAttempts = 0;

  String _error = '';

  Duration _position = Duration.zero;

  final Stopwatch _progressClock = Stopwatch();
  final Stopwatch _stableClock = Stopwatch();

  VideoController? get controller => _controller;

  LiveChannel? get channel => _channel;

  String get channelName => _channel?.title ?? '';

  bool get loading => _loading;
  bool get failed => _failed;
  bool get playing => _playing;

  String get error => _error;

  bool get hasChannel => _channel != null;

  // Audio and subtitle tracks.
  List<AudioTrack> get audioTracks =>
      List<AudioTrack>.unmodifiable(
        _player?.state.tracks.audio ?? <AudioTrack>[],
      );

  List<SubtitleTrack> get subtitleTracks =>
      List<SubtitleTrack>.unmodifiable(
        _player?.state.tracks.subtitle ?? <SubtitleTrack>[],
      );

  AudioTrack? get selectedAudio =>
      _player?.state.track.audio;

  SubtitleTrack? get selectedSubtitle =>
      _player?.state.track.subtitle;

  bool get canSelectTracks =>
      _player != null &&
      !_loading &&
      !_failed &&
      _authorized();

  Future<void> selectAudio(AudioTrack track) async {
    if (!canSelectTracks) return;

    final player = _player;
    final generation = _generation;

    if (player == null) return;

    await _enqueue(() async {
      if (!_current(generation) ||
          !identical(_player, player) ||
          _loading ||
          _failed) {
        return;
      }

      try {
        await player.setAudioTrack(track);

        if (_current(generation)) {
          _notify();
        }
      } catch (_) {
        // Track selection must not interrupt playback.
      }
    });
  }

  Future<void> selectSubtitle(SubtitleTrack track) async {
    if (!canSelectTracks) return;

    final player = _player;
    final generation = _generation;

    if (player == null) return;

    await _enqueue(() async {
      if (!_current(generation) ||
          !identical(_player, player) ||
          _loading ||
          _failed) {
        return;
      }

      try {
        await player.setSubtitleTrack(track);

        if (_current(generation)) {
          _notify();
        }
      } catch (_) {
        // Track selection must not interrupt playback.
      }
    });
  }

  Future<void> disableSubtitles() =>
      selectSubtitle(SubtitleTrack.no());

  Future<void> automaticSubtitles() =>
      selectSubtitle(SubtitleTrack.auto());

  Future<void> automaticAudio() =>
      selectAudio(AudioTrack.auto());

  bool _authorized() {
    if (_disposed) return false;

    try {
      return isAuthorized();
    } catch (_) {
      return false;
    }
  }

  bool _current(int generation) {
    return !_disposed &&
        generation == _generation &&
        _authorized();
  }

  void _notify() {
    if (!_disposed) {
      notifyListeners();
    }
  }

  Future<void> _enqueue(
    Future<void> Function() operation,
  ) {
    final next = _queue.then<void>(
      (_) => operation(),
    );

    _queue = next.catchError(
      (Object _) {},
    );

    return next;
  }

  bool _validAddress(String address) {
    final uri = Uri.tryParse(address);

    return uri != null &&
        uri.host.isNotEmpty &&
        ['http', 'https'].contains(uri.scheme);
  }

  Future<void> playChannel(
    LiveChannel channel,
  ) {
    if (!_authorized()) {
      return stop();
    }

    _reconnectTimer?.cancel();
    _reconnectTimer = null;

    final generation = ++_generation;

    _channel = channel;
    _loading = true;
    _failed = false;
    _playing = false;
    _paused = false;
    _error = '';
    _reconnectAttempts = 0;

    _notify();

    return _enqueue(() async {
      await _releasePlayer();

      if (!_current(generation)) return;

      await _start(
        generation,
        channel,
      );
    });
  }

  Future<void> retry() async {
    final selected = _channel;

    if (selected == null ||
        _loading ||
        !_authorized()) {
      return;
    }

    await playChannel(selected);
  }

  Future<void> _start(
    int generation,
    LiveChannel channel, {
    bool recovery = false,
  }) async {
    if (!_current(generation)) return;

    _loading = true;
    _failed = false;
    _playing = false;
    _paused = false;
    _error = '';

    _position = Duration.zero;

    _progressClock
      ..stop()
      ..reset();

    _stableClock
      ..stop()
      ..reset();

    _notify();

    final candidates = <String>{
      channel.url,
      if (channel.urlAlt != null)
        channel.urlAlt!,
    };

    final original = Uri.tryParse(channel.url);

    for (final address in candidates) {
      if (!_current(generation)) return;

      if (!_validAddress(address)) continue;

      final uri = Uri.parse(address);

      if (original?.scheme == 'https' &&
          uri.scheme != 'https') {
        continue;
      }

      final ready = Completer<void>();

      bool opening = true;

      try {
        final player = Player();

        _player = player;
        _controller = VideoController(player);

        bool active() =>
            _current(generation) &&
            identical(_player, player);

        // Update the available track list.
        _subscriptions.add(
          player.stream.tracks.listen((_) {
            if (!active()) return;
            _notify();
          }),
        );

        // Update the selected audio and subtitle.
        _subscriptions.add(
          player.stream.track.listen((_) {
            if (!active()) return;
            _notify();
          }),
        );

        _subscriptions.add(
          player.stream.playing.listen((value) {
            if (!active()) return;

            _playing = value;
            _notify();
          }),
        );

        _subscriptions.add(
          player.stream.position.listen((value) {
            if (!active()) return;

            if (value > Duration.zero &&
                !ready.isCompleted) {
              ready.complete();
            }

            if (value != _position) {
              _position = value;

              _progressClock
                ..reset()
                ..start();

              if (!_loading &&
                  !_failed &&
                  !_paused) {
                if (!_stableClock.isRunning) {
                  _stableClock.start();
                }

                if (_stableClock.elapsed >=
                    const Duration(seconds: 60)) {
                  _reconnectAttempts = 0;
                }
              }
            }
          }),
        );

        _subscriptions.add(
          player.stream.error.listen((error) {
            if (!active()) return;

            if (opening) {
              if (!ready.isCompleted) {
                ready.completeError(
                  StateError('PLAYBACK'),
                );
              }

              return;
            }

            if (_paused) return;

            _markFailed('PLAYBACK');
          }),
        );

        _subscriptions.add(
          player.stream.completed.listen((value) {
            if (!active() ||
                opening ||
                !value ||
                _paused) {
              return;
            }

            _markFailed('CONNECTION');
          }),
        );

        _notify();

        await Future.wait<void>([
          ready.future,

          player.open(
            Media(
              uri.toString(),
              httpHeaders: const {
                'User-Agent': 'TvAllStream/1.0',
                'Accept': '*/*',
              },
            ),
            play: true,
          ),
        ], eagerError: true).timeout(
          const Duration(seconds: 25),
        );

        opening = false;

        if (!active()) {
          await _releasePlayer();
          return;
        }

        _loading = false;
        _failed = false;
        _error = '';

        _progressClock
          ..reset()
          ..start();

        _notify();

        if (!recovery) {
          try {
            onChannelReady?.call(channel);
          } catch (_) {
            // Local history failure must not stop playback.
          }
        }

        return;
      } catch (_) {
        opening = false;

        await _releasePlayer();

        if (!_current(generation)) return;
      }
    }

    if (!_current(generation)) return;

    _markFailed('VIDEO');
  }

  void _markFailed(String error) {
    if (_disposed || _paused) return;

    _loading = false;
    _failed = true;
    _playing = false;
    _error = error;

    _stableClock
      ..stop()
      ..reset();

    _notify();

    _scheduleReconnect();
  }

  void _watchPlayback() {
    if (_disposed) return;

    if (!_authorized()) {
      if (_channel != null || _player != null) {
        unawaited(stop());
      }

      return;
    }

    if (_channel == null ||
        _loading ||
        _paused) {
      return;
    }

    if (_failed) {
      _scheduleReconnect();
      return;
    }

    if (_progressClock.isRunning &&
        _progressClock.elapsed >=
            const Duration(seconds: 20)) {
      _markFailed('TIMEOUT');
    }
  }

  void _scheduleReconnect() {
    if (_disposed ||
        !_authorized() ||
        _paused ||
        _channel == null ||
        _reconnectTimer != null ||
        _reconnectAttempts >= 3) {
      return;
    }

    const delays = [3, 5, 10];

    final generation = _generation;

    _reconnectTimer = Timer(
      Duration(
        seconds: delays[_reconnectAttempts],
      ),
      () {
        _reconnectTimer = null;

        if (!_current(generation) ||
            !_failed ||
            _paused) {
          return;
        }

        final selected = _channel;

        if (selected == null) return;

        _reconnectAttempts++;

        _loading = true;
        _notify();

        unawaited(
          _enqueue(() async {
            await _releasePlayer();

            if (!_current(generation)) return;

            await _start(
              generation,
              selected,
              recovery: true,
            );
          }),
        );
      },
    );
  }

  Future<void> togglePlay() async {
    if (!_authorized() ||
        _loading ||
        _failed) {
      return;
    }

    final player = _player;
    final generation = _generation;

    if (player == null) return;

    await _enqueue(() async {
      if (!_current(generation) ||
          !identical(_player, player)) {
        return;
      }

      try {
        if (_playing) {
          _paused = true;

          _reconnectTimer?.cancel();
          _reconnectTimer = null;

          _progressClock.stop();

          _stableClock
            ..stop()
            ..reset();

          await player.pause();
        } else {
          _paused = false;

          _progressClock
            ..reset()
            ..start();

          await player.play();
        }

        if (_current(generation)) {
          _notify();
        }
      } catch (_) {
        if (_current(generation)) {
          _paused = false;
          _markFailed('PLAYBACK');
        }
      }
    });
  }

  Future<void> _releasePlayer() async {
    final oldPlayer = _player;

    final oldSubscriptions =
        List<StreamSubscription<dynamic>>.of(
      _subscriptions,
    );

    _subscriptions.clear();

    _player = null;
    _controller = null;

    _notify();

    for (final subscription in oldSubscriptions) {
      try {
        await subscription.cancel();
      } catch (_) {}
    }

    if (oldPlayer != null) {
      try {
        await oldPlayer.stop();
      } catch (_) {}

      await oldPlayer.dispose();
    }
  }

  Future<void> stop() {
    if (_disposed) {
      return Future<void>.value();
    }

    _generation++;

    _reconnectTimer?.cancel();
    _reconnectTimer = null;

    _channel = null;
    _loading = false;
    _failed = false;
    _playing = false;
    _paused = false;
    _error = '';

    _progressClock
      ..stop()
      ..reset();

    _stableClock
      ..stop()
      ..reset();

    _notify();

    return _enqueue(_releasePlayer);
  }

  @override
  void dispose() {
    if (_disposed) return;

    _disposed = true;
    _generation++;

    _watchdog?.cancel();
    _reconnectTimer?.cancel();

    _progressClock.stop();
    _stableClock.stop();

    unawaited(
      _enqueue(_releasePlayer).catchError(
        (Object _) {},
      ),
    );

    super.dispose();
  }
}
