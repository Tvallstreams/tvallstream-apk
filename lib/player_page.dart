
// player_page.dart - BUILD 226

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:video_player/video_player.dart';

class PlayerPage extends StatefulWidget {
  final String title;
  final String url;
  final String? urlAlt;
  final String type;

  const PlayerPage({
    super.key,
    required this.title,
    required this.url,
    this.urlAlt,
    this.type = 'live',
  });

  @override
  State<PlayerPage> createState() => _PState();
}

class _PState extends State<PlayerPage> {
  VideoPlayerController? ctrl;
  final FocusNode focusNode = FocusNode();

  bool loading = true;
  bool showControls = true;
  bool failed = false;
  int generation = 0;
  String playbackError = '';

  String _safeError(Object error) {
    final message = error.toString().toLowerCase();
    final status = RegExp(r'(?:response code|http status|status code)\s*[:=]?\s*([45][0-9]{2})').firstMatch(message);
    if (status != null) return 'HTTP ${status.group(1)}';
    if (message.contains('timeout') || message.contains('timed out')) return 'Tempo de espera excedido';
    if (message.contains('ssl') || message.contains('certificate')) return 'Erro TLS/certificado';
    if (message.contains('decoder') || message.contains('codec')) return 'Erro de descodificacao';
    if (message.contains('unrecognizedinputformat') || message.contains('parser')) return 'Formato de video invalido ou nao suportado';
    if (message.contains('connection') || message.contains('socket')) return 'Erro de ligacao';
    return 'Erro do motor de video';
  }

  static const gold = Color(0xFFFFD700);

  @override
  void initState() {
    super.initState();
    _start();
  }

  Future<void> _start() async {
    final attempt = ++generation;

    final previous = ctrl;
    ctrl = null;

    setState(() {
      loading = true;
      failed = false;
      playbackError = '';
    });

    await previous?.dispose();

    if (!mounted || attempt != generation) return;

    final candidates = <String>{
      widget.url,
      if (widget.urlAlt != null) widget.urlAlt!,
    };

    final original = Uri.tryParse(widget.url);

    final errors = <String>[];
    for (final address in candidates) {
      if (!mounted || attempt != generation) return;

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

      VideoPlayerController? candidate;

      try {
        candidate = VideoPlayerController.networkUrl(
          uri,
          httpHeaders: const {
            'User-Agent': 'TvAllStream/1.0',
            'Accept': '*/*',
          },
          formatHint:
              uri.path.toLowerCase().endsWith('.m3u8')
                  ? VideoFormat.hls
                  : null,
          videoPlayerOptions: VideoPlayerOptions(
            mixWithOthers: false,
            allowBackgroundPlayback: false,
          ),
        );

        await candidate.initialize().timeout(
          const Duration(seconds: 25),
        );

        if (!mounted || attempt != generation) {
          await candidate.dispose();
          return;
        }

        await candidate.play();

        if (!mounted || attempt != generation) {
          await candidate.dispose();
          return;
        }

        ctrl = candidate;
        candidate.addListener(_update);

        setState(() {
          loading = false;
          failed = false;
        });

        return;
      } catch (error) {
        final format = uri.path.endsWith('.m3u8') ? 'HLS' : uri.path.endsWith('.ts') ? 'MPEG-TS' : 'Video';
        errors.add('$format: ${_safeError(error)}');
        await candidate?.dispose();
      }
    }

    if (!mounted || attempt != generation) return;

    setState(() {
      loading = false;
      failed = true;
      playbackError = errors.isEmpty ? 'Endereco invalido' : errors.join(' | ');
    });
  }

  void _update() {
    if (!mounted) return;

    setState(() {
      if (ctrl?.value.hasError == true) {
        playbackError = _safeError(ctrl?.value.errorDescription ?? '');
        failed = true;
        loading = false;
      }
    });
  }

  Future<void> _togglePlay() async {
    final c = ctrl;

    if (c == null || !c.value.isInitialized) return;

    try {
      if (c.value.isPlaying) {
        await c.pause();
      } else {
        await c.play();
      }
    } catch (_) {
      if (mounted) {
        setState(() => failed = true);
      }
    }
  }

  Future<void> _seek(int seconds) async {
    final c = ctrl;

    if (c == null ||
        !c.value.isInitialized ||
        widget.type == 'live') {
      return;
    }

    final target = (
      c.value.position.inMilliseconds +
      seconds * 1000
    ).clamp(
      0,
      c.value.duration.inMilliseconds,
    ).toInt();

    try {
      await c.seekTo(
        Duration(milliseconds: target),
      );
    } catch (_) {
      // Nao apresentar URLs ou credenciais.
    }
  }

  KeyEventResult _onKey(
    FocusNode node,
    KeyEvent event,
  ) {
    if (event is! KeyDownEvent) {
      return KeyEventResult.ignored;
    }

    final key = event.logicalKey;

    if (key == LogicalKeyboardKey.goBack ||
        key == LogicalKeyboardKey.escape) {
      Navigator.pop(context);
      return KeyEventResult.handled;
    }

    if (key == LogicalKeyboardKey.select ||
        key == LogicalKeyboardKey.enter ||
        key == LogicalKeyboardKey.numpadEnter ||
        key == LogicalKeyboardKey.gameButtonA) {
      if (failed && !loading) {
        _start();
      } else if (!loading) {
        _togglePlay();
      }

      return KeyEventResult.handled;
    }

    if (key == LogicalKeyboardKey.arrowLeft) {
      _seek(-10);
      return KeyEventResult.handled;
    }

    if (key == LogicalKeyboardKey.arrowRight) {
      _seek(10);
      return KeyEventResult.handled;
    }

    if (key == LogicalKeyboardKey.arrowUp ||
        key == LogicalKeyboardKey.arrowDown) {
      setState(() {
        showControls = !showControls;
      });

      return KeyEventResult.handled;
    }

    return KeyEventResult.ignored;
  }

  String _format(Duration duration) {
    String two(int n) =>
        n.toString().padLeft(2, '0');

    final hours = duration.inHours;
    final minutes = two(
      duration.inMinutes.remainder(60),
    );
    final seconds = two(
      duration.inSeconds.remainder(60),
    );

    return hours > 0
        ? '$hours:$minutes:$seconds'
        : '$minutes:$seconds';
  }

  @override
  void dispose() {
    generation++;
    focusNode.dispose();
    ctrl?.removeListener(_update);
    ctrl?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = ctrl;

    return Scaffold(
      backgroundColor: Colors.black,
      body: Focus(
        focusNode: focusNode,
        autofocus: true,
        onKeyEvent: _onKey,
        child: Center(
          child: loading
              ? const Column(
                  mainAxisAlignment:
                      MainAxisAlignment.center,
                  children: [
                    CircularProgressIndicator(
                      color: gold,
                    ),
                    SizedBox(height: 16),
                    Text(
                      'A ligar...',
                      style: TextStyle(
                        color: Colors.white,
                      ),
                    ),
                  ],
                )
              : failed || c == null
                  ? _errorScreen()
                  : _videoScreen(c),
        ),
      ),
    );
  }

  Widget _errorScreen() {
    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        const Icon(
          Icons.live_tv,
          color: gold,
          size: 56,
        ),
        const SizedBox(height: 16),
        Text(
          widget.title,
          style: const TextStyle(
            color: Colors.white,
            fontSize: 20,
          ),
        ),
        const SizedBox(height: 16),
        Text(
          playbackError.isEmpty ? 'Nao foi possivel reproduzir este conteudo.' : playbackError,
          textAlign: TextAlign.center,
          style: const TextStyle(
            color: Colors.redAccent,
          ),
        ),
        const SizedBox(height: 20),
        ElevatedButton(
          onPressed: _start,
          style: ElevatedButton.styleFrom(
            backgroundColor: gold,
            foregroundColor: Colors.black,
          ),
          child: const Text('TENTAR DE NOVO'),
        ),
        const SizedBox(height: 12),
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text(
            'VOLTAR',
            style: TextStyle(color: Colors.white),
          ),
        ),
      ],
    );
  }

  Widget _videoScreen(VideoPlayerController c) {
    return GestureDetector(
      onTap: () => setState(() {
        showControls = !showControls;
      }),
      child: Stack(
        fit: StackFit.expand,
        children: [
          Center(
            child: AspectRatio(
              aspectRatio: c.value.aspectRatio > 0
                  ? c.value.aspectRatio
                  : 16 / 9,
              child: VideoPlayer(c),
            ),
          ),
          if (showControls)
            Positioned(
              top: 0,
              left: 0,
              right: 0,
              child: Container(
                color: Colors.black87,
                padding: const EdgeInsets.all(16),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        widget.title,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 18,
                        ),
                      ),
                    ),
                    Text(
                      widget.type.toUpperCase(),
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
                padding: const EdgeInsets.all(16),
                child: Column(
                  children: [
                    if (widget.type != 'live')
                      VideoProgressIndicator(
                        c,
                        allowScrubbing: true,
                        colors: const VideoProgressColors(
                          playedColor: gold,
                          bufferedColor: Colors.grey,
                          backgroundColor: Colors.white24,
                        ),
                      ),
                    Row(
                      children: [
                        IconButton(
                          onPressed: _togglePlay,
                          icon: Icon(
                            c.value.isPlaying
                                ? Icons.pause
                                : Icons.play_arrow,
                            color: gold,
                            size: 32,
                          ),
                        ),
                        Text(
                          _format(c.value.position),
                          style: const TextStyle(
                            color: Colors.white,
                          ),
                        ),
                        const Spacer(),
                        Text(
                          widget.type == 'live'
                              ? 'LIVE'
                              : _format(c.value.duration),
                          style: const TextStyle(
                            color: gold,
                          ),
                        ),
                        const Spacer(),
                        ElevatedButton(
                          onPressed: () =>
                              Navigator.pop(context),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: gold,
                            foregroundColor: Colors.black,
                          ),
                          child: const Text('VOLTAR'),
                        ),
                      ],
                    ),
                    const Text(
                      'OK: PAUSA / PLAY   |   '
                      'SETAS: CONTROLOS   |   '
                      'BACK: VOLTAR',
                      style: TextStyle(
                        color: Colors.grey,
                        fontSize: 11,
                      ),
                    ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }
}
