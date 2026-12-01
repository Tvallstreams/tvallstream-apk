// player_page.dart - BUILD 210 - PLAYER DEFINITIVO - BetterPlayer ExoPlayer
import 'package:flutter/material.dart';
import 'package:better_player_plus/better_player_plus.dart';
import 'package:url_launcher/url_launcher.dart';

class PlayerPage extends StatefulWidget {
  final String title; final String url; final String? urlAlt; final String type;
  const PlayerPage({super.key, required this.title, required this.url, this.urlAlt, this.type='live'});
  @override State<PlayerPage> createState()=> _PState();
}

class _PState extends State<PlayerPage> {
  BetterPlayerController? ctrl;
  String? err;
  int attempt=0;
  String currentUrl='';
  List<String> triedUrls=[];

  @override void initState(){ super.initState(); currentUrl=widget.url; _init(currentUrl); }

  List<String> _candidates(String original){
    // Tenta varias extensoes - Xtream as vezes diz mkv mas serve mp4
    List<String> list=[];
    list.add(original);
    if(original.endsWith('.mkv')){ list.add(original.replaceAll('.mkv','.mp4')); list.add(original.replaceAll('.mkv','.m3u8')); }
    if(original.endsWith('.mp4')){ list.add(original.replaceAll('.mp4','.mkv')); }
    if(original.endsWith('.m3u8')){ list.add(original.replaceAll('.m3u8','.ts')); }
    if(widget.urlAlt!=null && !list.contains(widget.urlAlt)) list.add(widget.urlAlt!);
    // http <-> https
    if(original.startsWith('http://')) list.add(original.replaceFirst('http://','https://'));
    if(original.startsWith('https://')) list.add(original.replaceFirst('https://','http://'));
    return list.toSet().toList();
  }

  Future<void> _init(String u) async{
    setState((){ currentUrl=u; err=null; });
    try{
      final dataSource = BetterPlayerDataSource(
        BetterPlayerDataSourceType.network,
        u,
        headers: {
          'User-Agent': 'VLC/3.0.20 LibVLC/3.0.20',
          'Referer': 'http://tvallstream.org/',
          'Origin': 'http://tvallstream.org',
        },
        // IMPORTANTE: diz ao ExoPlayer que e HLS se for .m3u8, senao deixa auto
        videoFormat: u.endsWith('.m3u8') ? BetterPlayerVideoFormat.hls : BetterPlayerVideoFormat.other,
        // Buffer maior para IPTV - igual ao outro app
        bufferingConfiguration: const BetterPlayerBufferingConfiguration(minBufferMs: 5000, maxBufferMs: 30000, bufferForPlaybackMs: 2500, bufferForPlaybackAfterRebufferMs: 5000),
      );
      final config = BetterPlayerConfiguration(
        autoPlay: true,
        looping: false,
        fit: BoxFit.contain,
        autoDetectFullscreenDeviceOrientation: false,
        handleLifecycle: true,
        // Controlos iguais ao outro app - barra, play/pause, 10s
        controlsConfiguration: BetterPlayerControlsConfiguration(
          showControlsOnInitialize: true,
          enablePlayPause: true,
          enableFullscreen: true,
          enableMute: true,
          enableProgressText: true,
          enableProgressBar: true,
          enableSkips: true,
          forwardSkipTimeInMilliseconds: 10000,
          backwardSkipTimeInMilliseconds: 10000,
          controlBarColor: Colors.black87,
          progressBarPlayedColor: const Color(0xFFFFD700),
          progressBarHandleColor: const Color(0xFFFFD700),
          progressBarBufferedColor: Colors.grey,
          progressBarBackgroundColor: Colors.white24,
          showControls: true,
        ),
        // Se falhar, tenta proxima URL sozinho
        eventListener: (event){
          if(event.betterPlayerEventType == BetterPlayerEventType.exception){
            _tryNext();
          }
        },
      );
      ctrl?.dispose();
      final c = BetterPlayerController(config, betterPlayerDataSource: dataSource);
      if(mounted) setState(()=> ctrl=c);
    }catch(e){
      _tryNext();
    }
  }

  void _tryNext(){
    final cands = _candidates(widget.url);
    // Remove ja tentadas
    final remaining = cands.where((u)=> !triedUrls.contains(u)).toList();
    if(remaining.isEmpty){
      if(mounted) setState(()=> err='O player nao conseguiu abrir. Tenta com VLC.');
      return;
    }
    triedUrls.add(currentUrl);
    final next = remaining.first;
    if(mounted) setState(()=> currentUrl=next);
    _init(next);
  }

  Future<void> _openExternal() async{
    try{
      final uri = Uri.parse(currentUrl);
      if(await canLaunchUrl(uri)){
        await launchUrl(uri, mode: LaunchMode.externalApplication);
      }
    }catch(e){ setState(()=> err='Externo: $e'); }
  }

  Future<void> _openVlc() async{
    // Tenta abrir com VLC via intent - VLC abre tudo que o Flutter nao abre
    final vlcUrl = Uri.parse('vlc://$currentUrl');
    try{
      if(await canLaunchUrl(vlcUrl)){
        await launchUrl(vlcUrl, mode: LaunchMode.externalApplication);
      } else {
        await _openExternal();
      }
    }catch(_){ await _openExternal(); }
  }

  @override void dispose(){ ctrl?.dispose(); super.dispose(); }

  @override Widget build(BuildContext context){
    return Scaffold(backgroundColor: Colors.black, appBar: AppBar(backgroundColor: Colors.black, leading: IconButton(icon: const Icon(Icons.arrow_back, color: Colors.white), onPressed:()=> Navigator.pop(context)), title: Text(widget.title, style: const TextStyle(color: Colors.white, fontSize:14), overflow: TextOverflow.ellipsis)),
      body: err!=null? Center(child: SingleChildScrollView(padding: const EdgeInsets.all(20), child: Column(mainAxisAlignment: MainAxisAlignment.center, children:[
        const Icon(Icons.tv_off, color: Color(0xFFFFD700), size:48), const SizedBox(height:12),
        Text(widget.title, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold), textAlign: TextAlign.center),
        const SizedBox(height:8),
        Text('Tentamos: ${triedUrls.join(", ")}', style: const TextStyle(color: Colors.grey, fontSize:10), textAlign: TextAlign.center),
        const SizedBox(height:20),
        SizedBox(width: double.infinity, child: ElevatedButton(onPressed:(){ triedUrls.clear(); attempt=0; _init(widget.url); }, style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFFFFD700), padding: const EdgeInsets.symmetric(vertical:16)), child: const Text('TENTAR DE NOVO', style: TextStyle(color: Colors.black, fontWeight: FontWeight.bold)))),
        const SizedBox(height:10),
        SizedBox(width: double.infinity, child: ElevatedButton(onPressed: _openVlc, style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFFFF6600), padding: const EdgeInsets.symmetric(vertical:16)), child: const Text('ABRIR COM VLC (RECOMENDADO)', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)))),
        const SizedBox(height:10),
        SizedBox(width: double.infinity, child: ElevatedButton(onPressed: _openExternal, style: ElevatedButton.styleFrom(backgroundColor: Colors.grey[800], padding: const EdgeInsets.symmetric(vertical:16)), child: const Text('ABRIR COM PLAYER DO SISTEMA', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)))),
        const SizedBox(height:10),
        SizedBox(width: double.infinity, child: ElevatedButton(onPressed:()=> Navigator.pop(context), style: ElevatedButton.styleFrom(backgroundColor: Colors.grey[800]), child: const Text('VOLTAR', style: TextStyle(color: Colors.white)))),
      ])))
      : ctrl==null? const Center(child: Column(mainAxisAlignment: MainAxisAlignment.center, children:[ CircularProgressIndicator(color: Color(0xFFFFD700)), SizedBox(height:12), Text('A ligar stream...', style: TextStyle(color: Colors.white)) ]))
      : Column(children:[
        AspectRatio(aspectRatio: 16/9, child: BetterPlayer(controller: ctrl!)),
        Container(color: const Color(0xFF1A1A1A), padding: const EdgeInsets.all(10), child: Row(children:[
          const Icon(Icons.info, color: Color(0xFFFFD700), size:16),
          const SizedBox(width:6),
          Expanded(child: Text('A tocar: ${widget.title} - ${widget.type.toUpperCase()}', style: const TextStyle(color: Colors.white, fontSize:12), overflow: TextOverflow.ellipsis)),
          TextButton(onPressed: _openVlc, child: const Text('VLC', style: TextStyle(color: Color(0xFFFFD700), fontWeight: FontWeight.bold))),
        ])),
      ]),
    );
  }
}
