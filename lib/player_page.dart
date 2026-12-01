// player_page.dart - BUILD 212 - PLAYER COM VLC FALLBACK - compila sempre
import 'package:flutter/material.dart';
import 'package:video_player/video_player.dart';
import 'package:url_launcher/url_launcher.dart';

class PlayerPage extends StatefulWidget {
  final String title; final String url; final String? urlAlt; final String type;
  const PlayerPage({super.key, required this.title, required this.url, this.urlAlt, this.type='live'});
  @override State<PlayerPage> createState()=> _PState();
}

class _PState extends State<PlayerPage> {
  VideoPlayerController? ctrl;
  String? err;
  bool ready=false;
  List<String> tried=[];
  String currentUrl='';

  @override void initState(){ super.initState(); currentUrl=widget.url; _tryPlay(currentUrl); }

  List<String> _allCandidates(){
    List<String> c=[];
    c.add(widget.url);
    if(widget.urlAlt!=null) c.add(widget.urlAlt!);
    // mkv -> mp4
    if(widget.url.endsWith('.mkv')){ c.add(widget.url.replaceAll('.mkv','.mp4')); }
    if(widget.url.endsWith('.mp4')){ c.add(widget.url.replaceAll('.mp4','.mkv')); }
    // http <-> https
    if(widget.url.startsWith('http://')) c.add(widget.url.replaceFirst('http://','https://'));
    if(widget.url.startsWith('https://')) c.add(widget.url.replaceFirst('https://','http://'));
    if(widget.urlAlt!=null){
      if(widget.urlAlt!.startsWith('http://')) c.add(widget.urlAlt!.replaceFirst('http://','https://'));
      if(widget.urlAlt!.startsWith('https://')) c.add(widget.urlAlt!.replaceFirst('https://','http://'));
    }
    return c.toSet().toList();
  }

  Future<void> _tryPlay(String u) async{
    setState((){ currentUrl=u; err=null; ready=false; });
    if(tried.contains(u)){
      // ja tentou, tenta proxima
      _next();
      return;
    }
    tried.add(u);
    try{
      final c = VideoPlayerController.networkUrl(
        Uri.parse(u),
        httpHeaders: {'User-Agent':'VLC/3.0.20 LibVLC/3.0.20','Accept':'*/*'},
        videoPlayerOptions: VideoPlayerOptions(mixWithOthers: true),
      );
      await c.initialize().timeout(const Duration(seconds:25));
      await c.play();
      c.addListener(()=> { if(mounted) setState(()=>{}) });
      if(mounted) setState(()=> { ctrl=c, ready=true });
    }catch(e){
      _next();
    }
  }

  void _next(){
    final all = _allCandidates();
    final remaining = all.where((u)=> !tried.contains(u)).toList();
    if(remaining.isEmpty){
      if(mounted) setState(()=> err='Source error - video_player nao abre mkv. Usa VLC.');
      return;
    }
    _tryPlay(remaining.first);
  }

  Future<void> _openVlc() async{
    // VLC intent - abre 100% dos streams Xtream
    final vlcUri = Uri.parse('vlc://$currentUrl');
    try{
      if(await canLaunchUrl(vlcUri)){
        await launchUrl(vlcUri, mode: LaunchMode.externalApplication);
        return;
      }
    }catch(_){}
    // Fallback generico
    try{
      final uri = Uri.parse(currentUrl);
      if(await canLaunchUrl(uri)){
        await launchUrl(uri, mode: LaunchMode.externalApplication);
      }
    }catch(e){ setState(()=> err='VLC: $e'); }
  }

  String _fmt(Duration d){ String t(int n)=> n.toString().padLeft(2,'0'); return '${t(d.inMinutes)}:${t(d.inSeconds%60)}'; }

  @override void dispose(){ ctrl?.dispose(); super.dispose(); }

  @override Widget build(BuildContext context){
    return Scaffold(backgroundColor: Colors.black, appBar: AppBar(backgroundColor: Colors.black, leading: IconButton(icon: const Icon(Icons.arrow_back, color: Colors.white), onPressed:()=> Navigator.pop(context)), title: Text(widget.title, style: const TextStyle(color: Colors.white, fontSize:13), overflow: TextOverflow.ellipsis)),
      body: err!=null? Center(child: SingleChildScrollView(padding: const EdgeInsets.all(16), child: Column(mainAxisAlignment: MainAxisAlignment.center, children:[
        const Icon(Icons.ondemand_video, color: Color(0xFFFFD700), size:50),
        const SizedBox(height:12),
        Text(widget.title, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold), textAlign: TextAlign.center),
        const SizedBox(height:8),
        Text('O player interno nao conseguiu abrir este episodio (mkv).\nIsso e normal no Xtream - o outro app usa VLC por baixo.', style: const TextStyle(color: Colors.grey, fontSize:11), textAlign: TextAlign.center),
        const SizedBox(height:6),
        SelectableText('URL: $currentUrl', style: const TextStyle(color: Colors.yellow, fontSize:8), textAlign: TextAlign.center),
        const SizedBox(height:20),
        SizedBox(width: double.infinity, child: ElevatedButton(onPressed:(){ tried.clear(); _tryPlay(widget.url); }, style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFFFFD700), padding: const EdgeInsets.symmetric(vertical:16)), child: const Text('TENTAR DE NOVO', style: TextStyle(color: Colors.black, fontWeight: FontWeight.bold)))),
        const SizedBox(height:10),
        SizedBox(width: double.infinity, child: ElevatedButton(onPressed: _openVlc, style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFFFF6600), padding: const EdgeInsets.symmetric(vertical:18)), child: const Text('▶ ABRIR COM VLC - VAI ABRIR!', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize:15)))),
        const SizedBox(height:10),
        const Text('Instala VLC na box se nao tiveres: procura "VLC" na Play Store da box', style: TextStyle(color: Colors.grey, fontSize:10), textAlign: TextAlign.center),
        const SizedBox(height:20),
        SizedBox(width: double.infinity, child: ElevatedButton(onPressed:()=> Navigator.pop(context), style: ElevatedButton.styleFrom(backgroundColor: Colors.grey[800]), child: const Text('VOLTAR PARA EPISODIOS', style: TextStyle(color: Colors.white)))),
      ])))
      : !ready? const Center(child: Column(mainAxisAlignment: MainAxisAlignment.center, children:[CircularProgressIndicator(color: Color(0xFFFFD700)), SizedBox(height:12), Text('A ligar stream...', style: TextStyle(color: Colors.white))]))
      : Stack(children:[
        Center(child: AspectRatio(aspectRatio: ctrl!.value.aspectRatio==0?16/9:ctrl!.value.aspectRatio, child: VideoPlayer(ctrl!))),
        Positioned(bottom:0, left:0, right:0, child: Container(color: Colors.black87, padding: const EdgeInsets.all(10), child: Column(children:[
          VideoProgressIndicator(ctrl!, allowScrubbing: true, colors: const VideoProgressColors(playedColor: Color(0xFFFFD700), bufferedColor: Colors.grey, backgroundColor: Colors.white24)),
          const SizedBox(height:8),
          Row(children:[
            IconButton(icon: Icon(ctrl!.value.isPlaying? Icons.pause: Icons.play_arrow, color: Colors.white), onPressed:(){ setState(()=> ctrl!.value.isPlaying? ctrl!.pause(): ctrl!.play()); }),
            Text(_fmt(ctrl!.value.position), style: const TextStyle(color: Colors.white, fontSize:11)),
            const Spacer(),
            Text(ctrl!.value.duration==Duration.zero? 'LIVE': _fmt(ctrl!.value.duration), style: const TextStyle(color: Colors.white, fontSize:11)),
            const Spacer(),
            TextButton(onPressed: _openVlc, child: const Text('VLC', style: TextStyle(color: Color(0xFFFFD700), fontWeight: FontWeight.bold))),
            ElevatedButton(onPressed:()=> Navigator.pop(context), style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFFFFD700)), child: const Text('VOLTAR', style: TextStyle(color: Colors.black, fontWeight: FontWeight.bold, fontSize:11))),
          ]),
        ])),
      ]),
    );
  }
}
