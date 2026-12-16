import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:video_player/video_player.dart';

import 'recovery_policy.dart';

class _OpenCancelled implements Exception {
  const _OpenCancelled();
}

class Media3Engine {
  VideoPlayerController? _controller;

  Future<void> _queue = Future<void>.value();

  Completer<void>? _cancellation;

  int _generation = 0;
  bool _blocked = false;

  bool get releaseUncertain => _blocked;

  static const _releaseTimeout = Duration(seconds: 8);
  static const _commandTimeout = Duration(seconds: 8);

  VideoPlayerController? get controller =>
      _blocked ? null : _controller;

  void _invalidate() {
    ++_generation;

    final previous = _cancellation;
    _cancellation = null;

    if (previous != null && !previous.isCompleted) {
      previous.complete();
    }
  }

  Future<void> _enqueue(
    Future<void> Function() operation,
  ) {
    final next = _queue.then((_) => operation());

    _queue = next.catchError((Object _) {});

    return next;
  }

  Future<void> _interruptible(
    Future<void> operation,
    Completer<void> cancellation,
    Duration timeout,
  ) {
    return Future.any<void>([
      operation.timeout(timeout),
      cancellation.future.then<void>((_) {
        throw const _OpenCancelled();
      }),
    ]);
  }

  Future<void> open(
    Uri uri, {
    required bool Function() isAuthorized,
  }) {
    _invalidate();

    final generation = _generation;
    final cancellation = Completer<void>();

    _cancellation = cancellation;

    bool active() =>
        generation == _generation &&
        !cancellation.isCompleted &&
        isAuthorized();

    return _enqueue(() async {
      if (!active()) return;

      await _release();

      if (!active()) return;

      if (_blocked) {
        throw StateError('MEDIA3_RELEASE_UNCERTAIN');
      }

      if (!['http', 'https'].contains(uri.scheme) ||
          uri.host.isEmpty) {
        throw StateError('INVALID_URL');
      }

      final clock = Stopwatch()..start();

      final player = VideoPlayerController.networkUrl(
        uri,
        viewType: VideoViewType.platformView,
        formatHint: uri.path.toLowerCase().endsWith('.m3u8')
            ? VideoFormat.hls
            : null,
        httpHeaders: const {
          'User-Agent': 'TvAllStream/1.0',
          'Accept': '*/*',
        },
      );

      _controller = player;

      bool success = false;

      try {
        await _interruptible(
          player.initialize(),
          cancellation,
          RecoveryPolicy.openingTimeout,
        );

        if (!active()) return;

        await _interruptible(
          player.play(),
          cancellation,
          _commandTimeout,
        );

        if (!active()) return;

        success = true;

        debugPrint(
          '[TVAllstream][MEDIA3] started_ms=${clock.elapsedMilliseconds}',
        );
      } on _OpenCancelled {
        debugPrint('[TVAllstream][MEDIA3] OPEN_CANCELLED');
      } catch (_) {
        debugPrint('[TVAllstream][MEDIA3] OPEN_FAILED');
        throw StateError('MEDIA3_OPEN_FAILED');
      } finally {
        if (!success) {
          await _release();
        }
      }
    });
  }

  Future<void> _release() async {
    if (_blocked) {
      throw StateError('MEDIA3_RELEASE_UNCERTAIN');
    }

    final player = _controller;

    if (player == null) return;

    try {
      await player.dispose().timeout(_releaseTimeout);

      _controller = null;

      debugPrint('[TVAllstream][MEDIA3] RELEASE_OK');
    } catch (_) {
      _blocked = true;

      debugPrint('[TVAllstream][MEDIA3] RELEASE_UNCERTAIN');

      throw StateError('MEDIA3_RELEASE_UNCERTAIN');
    }
  }

  Future<void> close() {
    _invalidate();

    return _enqueue(_release);
  }
}