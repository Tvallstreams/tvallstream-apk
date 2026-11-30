import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:video_player/video_player.dart';

class PlayerPage extends StatefulWidget {
  final String streamUrl;
  final String channelName;
  final String macAddress;
  const PlayerPage({super.key, required this.streamUrl, required this.channelName, this.macAddress = ''});
  @override
  State<PlayerPage> createState() => _PlayerPageState();
}

class _PlayerPageState extends State<PlayerPage> {
  late VideoPlayerController _controller;
  bool _initialized = false;
  String _error = '';
  bool _showControls = true;

  @override
  void initState() {
    super.initState();
    _initPlayer();
  }

  Future<void> _initPlayer() async {
    try {
      _controller = VideoPlayerController.networkUrl(Uri.parse(widget.streamUrl));
      await _controller.initialize();
      await _controller.play();
      if (mounted) {
        setState(() => _initialized = true);
        Future.delayed(const Duration(seconds: 3), () {
          if (mounted) setState(() => _showControls = false);
        });
      }
    } catch (e) {
      if (mounted) setState(() => _error = 'Erro: $e\n${widget.streamUrl}');
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      body: Focus(
        autofocus: true,
        onKeyEvent: (node, event) {
          if (event is KeyDownEvent) {
            if (event.logicalKey == LogicalKeyboardKey.goBack || event.logicalKey == LogicalKeyboardKey.escape || event.logicalKey == LogicalKeyboardKey.select) {
              Navigator.pop(context);
              return KeyEventResult.handled;
            }
          }
          return KeyEventResult.ignored;
        },
        child: Stack(children: [
          Center(
            child: _error.isNotEmpty
                ? Column(mainAxisAlignment: MainAxisAlignment.center, children: [const Icon(Icons.error, color: Colors.red, size: 48), Text(_error, style: const TextStyle(color: Colors.white, fontSize: 11)), ElevatedButton(onPressed: () => Navigator.pop(context), child: const Text('Voltar'))])
                : _initialized ? AspectRatio(aspectRatio: _controller.value.aspectRatio, child: VideoPlayer(_controller)) : Column(mainAxisAlignment: MainAxisAlignment.center, children: [const CircularProgressIndicator(color: Color(0xFFC5A000)), const SizedBox(height: 10), Text(widget.channelName, style: const TextStyle(color: Colors.white))]),
          ),
          if (_showControls) Positioned(bottom: 0, left: 0, right: 0, child: Container(padding: const EdgeInsets.all(16), color: Colors.black54, child: Row(children: [IconButton(onPressed: () => Navigator.pop(context), icon: const Icon(Icons.arrow_back, color: Colors.white)), Expanded(child: Text(widget.channelName, style: const TextStyle(color: Colors.white))), IconButton(onPressed: () { setState(() { if (_controller.value.isPlaying) _controller.pause(); else _controller.play(); }); }, icon: Icon(_controller.value.isPlaying ? Icons.pause : Icons.play_arrow, color: Colors.white))]))),
        ]),
      ),
    );
  }
}
