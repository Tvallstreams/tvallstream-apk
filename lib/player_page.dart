// player_page.dart - BUILD 241 ANDROID

import 'dart:async';
import 'l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:media_kit/media_kit.dart';
import 'package:media_kit_video/media_kit_video.dart';

class LiveChannel {
  final String title;
  final String url;
  final String? urlAlt;
  const LiveChannel({required this.title, required this.url, this.urlAlt});
}

class PlayerPage extends StatefulWidget {
  final String title;
  final String url;
  final String? urlAlt;
  final String type;
  final int channelCount;
  final int initialChannelIndex;
  final LiveChannel Function(int)? channelAt;
  final void Function(int)? onLiveChannelReady;

  const PlayerPage({
    super.key,
    required this.title,
    required this.url,
    this.urlAlt,
    this.type = 'live',
    this.channelCount = 0,
    this.initialChannelIndex = 0,
    this.channelAt,
    this.onLiveChannelReady,
  });

  @override
  State<PlayerPage> createState() => _PState();
}

class _PState extends State<PlayerPage> {
  static const gold = Color(0xFFFFD700);

  final FocusNode focusNode = FocusNode();
  final FocusNode playFocus = FocusNode(debugLabel: 'Play/Pause');
  final FocusNode retryFocus = FocusNode(debugLabel: 'Retry');
  DateTime _lastPositionUpdate = DateTime.fromMillisecondsSinceEpoch(0);

  Player? player;
  VideoController? controller;

  final List<StreamSubscription<dynamic>> subscriptions = [];

  bool loading = true;
  bool failed = false;
  bool showControls = true;
  bool playing = false;
  double volume = 70;
  bool immersive = true;
  Timer? _controlsTimer;
  bool _dialogOpen = false;
  bool _leaving = false;
  late int _channelIndex;
  late LiveChannel _channel;
  bool _zapping = false;
  bool _showChannelName = false;
  Timer? _channelNameTimer;
  bool get _canZap => isLive && widget.channelAt != null && widget.channelCount > 1;

  Future<void> _zap(int delta) async {
    if (!_canZap || _zapping || loading || _leaving || _dialogOpen) return;
    final next = _channelIndex + delta;
    if (next < 0 || next >= widget.channelCount) return;
    _zapping = true;
    _channelNameTimer?.cancel();
    try {
      final channel = widget.channelAt!(next);
      setState(() {
        _channelIndex = next;
        _channel = channel;
        _showChannelName = true;
      });
      await _start(zapping: true);
      if (!mounted || _leaving) return;
      _channelNameTimer = Timer(const Duration(seconds: 3), () {
        if (mounted) setState(() => _showChannelName = false);
      });
    } finally {
      _zapping = false;
    }
  }

  void _armControls() {
    _controlsTimer?.cancel();
    if (!showControls || loading || failed || !playing || _dialogOpen || _leaving) return;
    _controlsTimer = Timer(const Duration(seconds: 5), () {
      if (!mounted || _dialogOpen || _leaving || ModalRoute.of(context)?.isCurrent != true) return;
      focusNode.requestFocus();
      setState(() => showControls = false);
    });
  }

  Future<void> _leave() async {
    if (_leaving) return;
    _leaving = true;
    _reconnectTimer?.cancel();
    _watchdog?.cancel();
    _controlsTimer?.cancel();
    if (mounted) Navigator.of(context).pop(isLive && widget.channelAt != null ? _channelIndex : null);
  }

  Future<void> _chooseTrack(bool audio) async {
    final p = player;
    if (p == null || _dialogOpen) return;
    _dialogOpen = true;
    _controlsTimer?.cancel();
    try {
      final List<dynamic> tracks = audio ? p.state.tracks.audio : p.state.tracks.subtitle;
      await showDialog<void>(context: context, builder: (ctx) => SimpleDialog(
        title: Text(audio ? AppLocalizations.of(ctx).audioTrack : AppLocalizations.of(ctx).subtitleTrack),
        children: [
          for (final track in tracks)
            SimpleDialogOption(
              onPressed: () async {
                try {
                  if (audio && track is AudioTrack) await p.setAudioTrack(track);
                  if (!audio && track is SubtitleTrack) await p.setSubtitleTrack(track);
                } catch (_) {}
                if (ctx.mounted) Navigator.of(ctx).pop();
              },
              child: Text([track.title, track.language, track.id].where((v) => v != null && v.toString().isNotEmpty).join(' · ')),
            ),
          SimpleDialogOption(onPressed: () => Navigator.of(ctx).pop(), child: Text(AppLocalizations.of(ctx).back)),
        ],
      ));
    } finally {
      _dialogOpen = false;
      if (mounted) { _focusPlay(); _armControls(); }
    }
  }

  Future<void> _volumeDialog() async {
    if (_dialogOpen) return;
    _dialogOpen = true;
    _controlsTimer?.cancel();
    try {
      await showDialog<void>(context: context, builder: (ctx) => StatefulBuilder(
        builder: (ctx, refresh) => AlertDialog(
          title: Text(AppLocalizations.of(context).volume),
          content: Row(mainAxisSize: MainAxisSize.min, children: [
            IconButton(autofocus: true, style: _remoteStyle, onPressed: () async { await _setVolume((volume - 5).clamp(0.0, 100.0).toDouble()); if (ctx.mounted) refresh(() {}); }, icon: const Icon(Icons.remove)),
            Text('${volume.round()}%'),
            IconButton(style: _remoteStyle, onPressed: () async { await _setVolume((volume + 5).clamp(0.0, 100.0).toDouble()); if (ctx.mounted) refresh(() {}); }, icon: const Icon(Icons.add)),
          ]),
          actions: [TextButton(style: _remoteStyle, onPressed: () => Navigator.of(ctx).pop(), child: const Text('OK'))],
        ),
      ));
    } finally {
      _dialogOpen = false;
      if (mounted) { _focusPlay(); _armControls(); }
    }
  }


  Future<void> _setVolume(double value) async {
    final p = player;
    if (p == null || loading || failed) return;
    try {
      await p.setVolume(value);
      if (mounted && identical(player, p)) {
        setState(() => volume = value);
      }
    } catch (_) {}
  }

  Future<void> _toggleFullscreen() async {
    final next = !immersive;
    await SystemChrome.setEnabledSystemUIMode(
      next ? SystemUiMode.immersiveSticky : SystemUiMode.edgeToEdge,
    );
    if (mounted) setState(() => immersive = next);
  }

  Timer? _watchdog;
  Timer? _reconnectTimer;
  int _reconnectAttempts = 0;
  bool _userPaused = false;
  bool _completed = false;
  Duration _resumePosition = Duration.zero;
  final Stopwatch _progressClock = Stopwatch()..start();
  final Stopwatch _stableClock = Stopwatch();

  void _watchPlayback() {
    if (!mounted || _leaving || loading || _dialogOpen || _zapping ||
        _userPaused || _completed ||
        ModalRoute.of(context)?.isCurrent != true) return;
    if (failed) {
      if (playbackError != 'INVALID_URL') _scheduleReconnect();
      return;
    }
    if (_progressClock.elapsed >= const Duration(seconds: 20)) {
      _stableClock.stop();
      _stableClock.reset();
      setState(() { failed = true; playbackError = 'TIMEOUT'; });
      _scheduleReconnect();
    }
  }

  void _scheduleReconnect() {
    if (_reconnectTimer != null || _reconnectAttempts >= 3 ||
        _leaving || _userPaused || _completed) return;
    final attempt = generation;
    const delays = [3, 5, 10];
    _reconnectTimer = Timer(Duration(seconds: delays[_reconnectAttempts]), () {
      _reconnectTimer = null;
      if (!mounted || _leaving || generation != attempt || !failed ||
          _dialogOpen || _userPaused || _completed ||
          ModalRoute.of(context)?.isCurrent != true) return;
      _reconnectAttempts++;
      unawaited(_start(recovery: true));
    });
  }

  int generation = 0;

  String playbackError = '';

  Duration position = Duration.zero;
  Duration duration = Duration.zero;

  bool get isLive => widget.type == 'live';

  @override
  void initState() {
    super.initState();
    _channelIndex = widget.initialChannelIndex;
    _channel = LiveChannel(title: widget.title, url: widget.url, urlAlt: widget.urlAlt);
    HardwareKeyboard.instance.addHandler(_observeKey);
    unawaited(SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky));
    _watchdog = Timer.periodic(const Duration(seconds: 1), (_) => _watchPlayback());
    _start();
  }

  String _safeError(Object error) {
    if (error is StateError) {
      final code = error.message.toString();
      if (RegExp(r'^(HTTP [45][0-9]{2}|TIMEOUT|TLS|DECODER|CONNECTION|VIDEO)$').hasMatch(code)) return code;
    }
    final message = error.toString().toLowerCase();

    final status = RegExp(
      r'(?:response code|http status|status code)\s*[:=]?\s*([45][0-9]{2})',
    ).firstMatch(message);

    if (status != null) {
      return 'HTTP ${status.group(1)}';
    }

    if (message.contains('timeout') ||
        message.contains('timed out')) {
      return 'TIMEOUT';
    }

    if (message.contains('ssl') ||
        message.contains('certificate') ||
        message.contains('tls')) {
      return 'TLS';
    }

    if (message.contains('decoder') ||
        message.contains('codec')) {
      return 'DECODER';
    }

    if (message.contains('connection') ||
        message.contains('socket')) {
      return 'CONNECTION';
    }

    return 'VIDEO';
  }

  Future<void> _releasePlayer() async {
    final oldPlayer = player;
    final oldSubscriptions =
        List<StreamSubscription<dynamic>>.from(subscriptions);

    subscriptions.clear();
    player = null;
    controller = null;

    for (final subscription in oldSubscriptions) {
      await subscription.cancel();
    }

    try {
      await oldPlayer?.dispose();
    } catch (_) {
      // Nao apresentar dados privados.
    }
  }

  Future<void> _start({bool zapping = false, bool recovery = false}) async {
    if (!mounted || _leaving) return;
    _reconnectTimer?.cancel();
    _reconnectTimer = null;
    if (!recovery) {
      _reconnectAttempts = 0;
      _resumePosition = Duration.zero;
    }
    _userPaused = false;
    _completed = false;
    _stableClock.stop();
    _stableClock.reset();
    _progressClock.reset();
    _controlsTimer?.cancel();
    final attempt = ++generation;

    if (!mounted) return;

    setState(() {
      loading = true;
      showControls = !zapping;
      failed = false;
      playing = false;
      playbackError = '';
      position = Duration.zero;
      duration = Duration.zero;
    });

    await _releasePlayer();

    if (!mounted || _leaving || attempt != generation) return;

    final candidates = <String>{
      _channel.url,
      if (_channel.urlAlt != null) _channel.urlAlt!,
    };

    final original = Uri.tryParse(_channel.url);
    final errors = <String>[];

    for (final address in candidates) {
      if (!mounted || _leaving || attempt != generation) return;

      final uri = Uri.tryParse(address);

      if (uri == null ||
          uri.host.isEmpty ||
          !['http', 'https'].contains(uri.scheme)) {
        continue;
      }

      if (original?.scheme == 'https' &&
          uri.scheme != 'https') {
        continue;
      }

      final ready = Completer<void>();
      bool opening = true;

      try {
        final p = Player();
        player = p;

        final vc = VideoController(p);
        controller = vc;

        bool active() =>
            mounted &&
            !_leaving &&
            attempt == generation &&
            identical(player, p);

        subscriptions.add(
          p.stream.playing.listen((value) {
            if (!active()) return;

            setState(() {
              playing = value;
            });
            _armControls();
          }),
        );

        subscriptions.add(
          p.stream.position.listen((value) {
            if (!active()) return;

            if (value > Duration.zero &&
                !ready.isCompleted) {
              ready.complete();
            }

            if (value != position) {
              _progressClock.reset();
              if (!loading && !failed && !_userPaused) {
                if (!isLive && value > Duration.zero) _resumePosition = value;
                if (!_stableClock.isRunning) _stableClock.start();
                if (_stableClock.elapsed >= const Duration(seconds: 60)) {
                  _reconnectAttempts = 0;
                }
              }
            }
            position = value;
            final now = DateTime.now();
            if (now.difference(_lastPositionUpdate).inMilliseconds >= 250) {
              _lastPositionUpdate = now;
              setState(() {});
            }
          }),
        );

        subscriptions.add(
          p.stream.duration.listen((value) {
            if (!active()) return;

            setState(() {
              duration = value;
            });
          }),
        );

        subscriptions.add(p.stream.completed.listen((value) {
          if (!active() || opening || !value) return;
          if (!isLive && duration > Duration.zero &&
              position >= duration - const Duration(seconds: 3)) {
            _completed = true;
            _reconnectTimer?.cancel();
            _reconnectTimer = null;
          } else if (!_userPaused) {
            _stableClock.stop();
            _stableClock.reset();
            setState(() { failed = true; playbackError = 'CONNECTION'; });
          }
        }));

        subscriptions.add(
          p.stream.error.listen((error) {
            if (!active()) return;

            if (opening) {
              if (!ready.isCompleted) {
                ready.completeError(
                  StateError(_safeError(error)),
                );
              }
            } else {
              if (_completed || _userPaused) return;
              _stableClock.stop();
              _stableClock.reset();
              setState(() {
                failed = true;
                loading = false;
                playbackError = _safeError(error);
              });

              unawaited(
                p.stop().catchError((Object _) {}),
              );
            }
          }),
        );

        await Future.wait<void>([
          ready.future,
          p.open(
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

        if (!active()) return;

        await p.setVolume(volume);
        if (recovery && !isLive && _resumePosition > Duration.zero && active()) {
          final target = _resumePosition;
          try {
            await p.seek(target).timeout(const Duration(seconds: 10));
          } catch (_) { /* Stream may not support seeking. */ }
        }
        opening = false;
        _progressClock.reset();

        if (!active()) return;

        setState(() {
          loading = false;
          failed = false;
        });
        if (isLive && !recovery) {
          widget.onLiveChannelReady?.call(_channelIndex);
        }
        if (zapping) {
          focusNode.requestFocus();
        } else {
          _focusPlay();
          _armControls();
        }

        return;
      } catch (error) {
        opening = false;

        if (!mounted || _leaving || attempt != generation) {
          return;
        }

        final path = uri.path.toLowerCase();

        final format = path.endsWith('.m3u8')
            ? 'HLS'
            : path.endsWith('.ts')
                ? 'MPEG-TS'
                : 'Video';

        errors.add('$format: ${_safeError(error)}');

        await _releasePlayer();
      }
    }

    if (!mounted || _leaving || attempt != generation) return;

    setState(() {
      loading = false;
      failed = true;

      playbackError = errors.isEmpty
          ? 'INVALID_URL'
          : errors.join(' | ');
    });
  }

  Future<void> _togglePlay() async {
    final p = player;

    if (p == null || loading || failed) return;

    try {
      if (playing) {
        _userPaused = true;
        _stableClock.stop();
        _stableClock.reset();
        await p.pause();
      } else {
        _userPaused = false;
        _completed = false;
        _progressClock.reset();
        await p.play();
      }
    } catch (_) {
      if (!mounted || !identical(player, p)) return;

      _userPaused = false;
      setState(() {
        failed = true;
        playbackError = 'PLAYBACK';
      });
    }
  }

  Future<void> _seek(int seconds) async {
    final p = player;

    if (p == null ||
        isLive ||
        loading ||
        failed ||
        duration <= Duration.zero) {
      return;
    }

    final target = (
      position.inMilliseconds + seconds * 1000
    ).clamp(
      0,
      duration.inMilliseconds,
    ).toInt();

    try {
      await p.seek(
        Duration(milliseconds: target),
      );
    } catch (_) {
      // Nao apresentar URLs ou credenciais.
    }
  }

  Future<void> _seekTo(double value) async {
    final p = player;

    if (p == null || isLive || loading || failed) {
      return;
    }

    try {
      await p.seek(
        Duration(milliseconds: value.toInt()),
      );
    } catch (_) {
      // Nao apresentar URLs ou credenciais.
    }
  }

  bool _observeKey(KeyEvent event) {
    if (mounted && ModalRoute.of(context)?.isCurrent == true && (event is KeyDownEvent || event is KeyRepeatEvent)) _armControls();
    return false;
  }

  KeyEventResult _onKey(
    FocusNode node,
    KeyEvent event,
  ) {
    if (event is! KeyDownEvent) {
      return KeyEventResult.ignored;
    }

    final key = event.logicalKey;
    _armControls();

    if (key == LogicalKeyboardKey.goBack ||
        key == LogicalKeyboardKey.escape) {
      unawaited(_leave());
      return KeyEventResult.handled;
    }

    if (key == LogicalKeyboardKey.mediaPlayPause) {
      _togglePlay();
      return KeyEventResult.handled;
    }
    if (_canZap && !showControls && !_dialogOpen &&
        (key == LogicalKeyboardKey.arrowUp || key == LogicalKeyboardKey.arrowDown)) {
      unawaited(_zap(key == LogicalKeyboardKey.arrowUp ? 1 : -1));
      return KeyEventResult.handled;
    }
    if (!showControls && !loading && !failed) {
      setState(() => showControls = true);
      _focusPlay();
      _armControls();
      return KeyEventResult.handled;
    }
    if (focusNode.hasPrimaryFocus && !loading) {
      if (failed) {
        retryFocus.requestFocus();
      } else {
        _focusPlay();
      }
      return KeyEventResult.handled;
    }

    return KeyEventResult.ignored;
  }

  void _focusPlay() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && !loading && !failed && showControls &&
          ModalRoute.of(context)?.isCurrent == true) {
        playFocus.requestFocus();
      }
    });
  }

  static final ButtonStyle _remoteStyle = ButtonStyle(
    foregroundColor: WidgetStateProperty.resolveWith<Color>((states) =>
        states.contains(WidgetState.focused) ? Colors.black : gold),
    backgroundColor: WidgetStateProperty.resolveWith<Color>((states) =>
        states.contains(WidgetState.focused) ? gold : Colors.transparent),
    side: WidgetStateProperty.resolveWith<BorderSide>((states) =>
        states.contains(WidgetState.focused)
            ? const BorderSide(color: Colors.white, width: 3)
            : BorderSide.none),
  );

  String _format(Duration value) {
    String two(int n) =>
        n.toString().padLeft(2, '0');

    final hours = value.inHours;
    final minutes =
        two(value.inMinutes.remainder(60));
    final seconds =
        two(value.inSeconds.remainder(60));

    return hours > 0
        ? '$hours:$minutes:$seconds'
        : '$minutes:$seconds';
  }

  @override
  void dispose() {
    _watchdog?.cancel();
    _reconnectTimer?.cancel();
    HardwareKeyboard.instance.removeHandler(_observeKey);
    _controlsTimer?.cancel();
    _channelNameTimer?.cancel();
    generation++;
    unawaited(SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge));
    focusNode.dispose();
    playFocus.dispose();
    retryFocus.dispose();
    unawaited(_releasePlayer());
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final vc = controller;
    final l = AppLocalizations.of(context);

    return PopScope(canPop: false, onPopInvoked: (didPop) {
      if (!didPop && !_leaving) unawaited(_leave());
    }, child: Scaffold(
      backgroundColor: Colors.black,
      body: Listener(onPointerDown: (_) => _armControls(), child: Shortcuts(
        shortcuts: const <ShortcutActivator, Intent>{
          SingleActivator(LogicalKeyboardKey.select): ActivateIntent(),
          SingleActivator(LogicalKeyboardKey.gameButtonA): ActivateIntent(),
          SingleActivator(LogicalKeyboardKey.enter): ActivateIntent(),
          SingleActivator(LogicalKeyboardKey.numpadEnter): ActivateIntent(),
        },
        child: Focus(
        focusNode: focusNode,
        autofocus: true,
        onKeyEvent: _onKey,
        child: FocusTraversalGroup(child: Stack(
          fit: StackFit.expand,
          children: [
            if (vc != null && !failed)
              Video(
                controller: vc,
                controls: NoVideoControls,
                fit: BoxFit.contain,
              ),

            if (loading)
              Container(
                color: Colors.black87,
                child: Center(
                  child: Column(
                    mainAxisAlignment:
                        MainAxisAlignment.center,
                    children: [
                      const CircularProgressIndicator(
                        color: gold,
                      ),
                      const SizedBox(height: 16),
                      Text(
                        l.loading,
                        style: const TextStyle(
                          color: Colors.white,
                        ),
                      ),
                      const SizedBox(height: 20),
                      TextButton(
                        onPressed: () =>
                            _leave(),
                        child: Text(
                          l.back.toUpperCase(),
                          style: const TextStyle(color: gold),
                        ),
                      ),
                    ],
                  ),
                ),
              )
            else if (failed || vc == null)
              _errorScreen()
            else
              _videoControls(),
            if (_showChannelName && !showControls && !failed)
              Positioned(top: 20, left: 24, right: 24, child: IgnorePointer(
                child: Align(alignment: Alignment.topLeft, child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
                  color: Colors.black87,
                  child: Text(_channel.title, style: const TextStyle(color: gold, fontSize: 20)),
                )),
              )),
          ],
        ),
      )))),
    ));
  }

  Widget _errorScreen() {
    final l = AppLocalizations.of(context);
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          const Icon(
            Icons.live_tv,
            color: gold,
            size: 56,
          ),
          const SizedBox(height: 16),
          Text(
            _channel.title,
            textAlign: TextAlign.center,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 20,
            ),
          ),
          const SizedBox(height: 16),
          Text(
            playbackError.isEmpty
                ? l.error
                : '${l.error}: $playbackError',
            textAlign: TextAlign.center,
            style: const TextStyle(
              color: Colors.redAccent,
            ),
          ),
          const SizedBox(height: 20),
          ElevatedButton(
            onPressed: _start,
            focusNode: retryFocus,
            autofocus: true,
            style: _remoteStyle,
            child: Text(l.retry.toUpperCase()),
          ),
          const SizedBox(height: 12),
          TextButton(
            onPressed: () => _leave(),
            child: Text(
              l.back.toUpperCase(),
              style: const TextStyle(color: Colors.white),
            ),
          ),
        ],
      ),
    );
  }

  Widget _videoControls() {
    final l = AppLocalizations.of(context);
    final max = duration.inMilliseconds > 0
        ? duration.inMilliseconds.toDouble()
        : 1.0;

    final current = position.inMilliseconds
        .toDouble()
        .clamp(0.0, max)
        .toDouble();

    return Stack(
      fit: StackFit.expand,
      children: [
        GestureDetector(
          behavior: HitTestBehavior.translucent,
          onTap: () {
            setState(() {
              showControls = !showControls;
            });
            if (showControls) {
              _focusPlay();
              _armControls();
            } else {
              _controlsTimer?.cancel();
              focusNode.requestFocus();
            }
          },
        ),

        if (showControls)
          Positioned(
            top: 0,
            left: 0,
            right: 0,
            child: Container(
              color: Colors.black87,
              padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 10),
              child: Row(
                children: [
                  IconButton(style: _remoteStyle, tooltip: l.back, onPressed: () => _leave(), icon: const Icon(Icons.arrow_back)),
                  Expanded(
                    child: Text(
                      _channel.title,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 18,
                      ),
                    ),
                  ),
                  Text(
                    (isLive ? l.liveTv : widget.type == 'vod' ? l.movies : l.series).toUpperCase(),
                    style: const TextStyle(
                      color: gold,
                    ),
                  ),
                ],
              ),
            ),
          ),

        if (showControls)
          Positioned(
            bottom: 0,
            left: 0,
            right: 0,
            child: Container(
              color: Colors.black87,
              padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 10),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (!isLive)
                    LinearProgressIndicator(value: current / max, color: gold, backgroundColor: Colors.white24),

                  SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Row(
                    children: [
                      IconButton(style: _remoteStyle, 
                        focusNode: playFocus,
                        autofocus: true,
                        tooltip: playing ? l.pause : l.play,
                        onPressed: _togglePlay,
                        icon: Icon(
                          playing
                              ? Icons.pause
                              : Icons.play_arrow,
                          size: 32,
                        ),
                      ),

                      if (!isLive)
                        IconButton(style: _remoteStyle, 
                          tooltip: '−10 s',
                          onPressed: () => _seek(-10),
                          icon: const Icon(
                            Icons.replay_10,
                          ),
                        ),

                      if (!isLive)
                        IconButton(style: _remoteStyle, 
                          tooltip: '+10 s',
                          onPressed: () => _seek(10),
                          icon: const Icon(
                            Icons.forward_10,
                          ),
                        ),

                      Text(
                        _format(position),
                        style: const TextStyle(
                          color: Colors.white,
                        ),
                      ),

                      const SizedBox(width: 12),

                      Text(
                        isLive
                            ? l.liveTv.toUpperCase()
                            : _format(duration),
                        style: const TextStyle(
                          color: gold,
                        ),
                      ),

                      const SizedBox(width: 12),

                      IconButton(style: _remoteStyle, 
                        tooltip: l.reload,
                        onPressed: _start,
                        icon: const Icon(
                          Icons.refresh,
                        ),
                      ),

                      IconButton(style: _remoteStyle, 
                        tooltip: l.volume,
                        onPressed: _volumeDialog,
                        icon: Icon(volume == 0 ? Icons.volume_off : Icons.volume_up),
                      ),
                      IconButton(style: _remoteStyle, tooltip: l.audioTrack, onPressed: () => _chooseTrack(true), icon: const Icon(Icons.audiotrack)),
                       IconButton(style: _remoteStyle, tooltip: l.subtitleTrack, onPressed: () => _chooseTrack(false), icon: const Icon(Icons.subtitles)),
                      IconButton(style: _remoteStyle, tooltip: l.fullscreen, onPressed: _toggleFullscreen, icon: Icon(immersive ? Icons.fullscreen_exit : Icons.fullscreen)),
                      ElevatedButton(
                        onPressed: () =>
                            _leave(),
                        style: _remoteStyle,
                        child: Text(l.back.toUpperCase()),
                      ),
                    ],
                  )),

                ],
              ),
            ),
          ),
      ],
    );
  }
}
