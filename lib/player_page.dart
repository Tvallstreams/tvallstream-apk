// player_page.dart - BUILD 215 - PLAYER INTERNO SEM VLC EXTERNO - tenta m3u8 para mkv
import 'package:flutter/material.dart';
import 'package:video_player/video_player.dart';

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
  String status='A ligar...';

  @override void initState(){ super.initState(); currentUrl=widget.url; _tryPlay(currentUrl); }

  List<String> _candidates(){
    List<String> c=[];
    final base = widget.url;
    // Original
    c.add(base);
    if(widget.urlAlt!=null) c.add(widget.urlAlt!);
    
    // Para SERIES/FILMES com .mkv - tenta m3u8 que video_player abre melhor!
    // Xtream: /series/user/pass/id.mkv -> /series/user/pass/id.m3u8 (HLS)
    if(base.endsWith('.mkv')){
      c.add(base.replaceAll('.mkv','.m3u8')); // HLS - melhor para video_player
      c.add(base.replaceAll('.mkv','.mp4'));  // mp4 fallback
    }
    if(base.endsWith('.mp4')){
      c.add(base.replaceAll('.mp4','.m3u8'));
      c.add(base.replaceAll('.mp4','.mkv'));
    }
    if(base.endsWith('.avi')){
      c.add(base.replaceAll('.avi','.m3u8'));
      c.add(base.replaceAll('.avi','.mp4'));
    }
    // http <-> https
    List<String> extra=[];
    for(final u in c){
      if(u.startsWith('http://')) extra.add(u.replaceFirst('http://','https://'));
      if(u.startsWith('https://')) extra.add(u.replaceFirst('https://','http://'));
    }
    c.addAll(extra);
    return c.toSet().toList();
  }

  Future<void> _tryPlay(String u) async{
    if(tried.contains(u)){ _next(); return; }
    setState((){ currentUrl=u; err=null; ready=false; status='A tentar: ${u.split('/').last}'; });
    tried.add(u);
    try{
      // video_player com VLC UA e formato auto-detect
      final isHls = u.endsWith('.m3u8');
      final c = VideoPlayerController.networkUrl(
        Uri.parse(u),
        httpHeaders: {
          'User-Agent':'VLC/3.0.20 LibVLC/3.0.20',
          'Referer':'http://tvallstream.org/',
          'Accept':'*/*',
          'Connection':'keep-alive',
        },
        formatHint: isHls ? VideoFormat.hls : VideoFormat.other,
        videoPlayerOptions: VideoPlayerOptions(mixWithOthers: true, allowBackgroundPlayback: false),
      );
      await c.initialize().timeout(const Duration(seconds:30));
      await c.play();
      c.addListener(()=> { if(mounted) setState(()=>{}) });
      if(mounted) setState(()=> { ctrl=c, ready=true, status='A tocar' });
    }catch(e){
      print('Falhou $u: $e');
      _next();
    }
  }

  void _next(){
    final all = _candidates();
    final remaining = all.where((u)=> !tried.contains(u)).toList();
    if(remaining.isEmpty){
      if(mounted) setState(()=> err='O player interno nao abriu. Tenta outro episodio ou LIVE.');
      return;
    }
    _tryPlay(remaining.first);
  }

  String _fmt(Duration d){ String two(int n)=> n.toString().padLeft(2,'0'); return '${two(d.inMinutes.remainder(60))}:${two(d.inSeconds.remainder(60))}'; }

  @override void dispose(){ ctrl?.dispose(); super.dispose(); }

  @override Widget build(BuildContext context){
    return Scaffold(backgroundColor: Colors.black, appBar: AppBar(backgroundColor: Colors.black, leading: IconButton(icon: const Icon(Icons.arrow_back, color: Colors.white), onPressed:()=> Navigator.pop(context)), title: Column(crossAxisAlignment: CrossAxisAlignment.start, children:[ Text(widget.title, style: const TextStyle(color: Colors.white, fontSize:12), overflow: TextOverflow.ellipsis), Text(status, style: const TextStyle(color: Color(0xFFFFD700), fontSize:9)) ])),
      body: err!=null? Center(child: SingleChildScrollView(padding: const EdgeInsets.all(16), child: Column(mainAxisAlignment: MainAxisAlignment.center, children:[
        const Icon(Icons.play_circle_outline, color: Color(0xFFFFD700), size:50),
        const SizedBox(height:12),
        Text(widget.title, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize:14), textAlign: TextAlign.center),
        const SizedBox(height:8),
        Text('Tentamos ${tried.length} formatos:', style: const TextStyle(color: Colors.grey, fontSize:10)),
        const SizedBox(height:4),
        ...tried.map((u)=> Text(u.split('/').last, style: const TextStyle(color: Colors.yellow, fontSize:8))).toList(),
        const SizedBox(height:16),
        Text('Erro: $err', style: const TextStyle(color: Colors.red, fontSize:10), textAlign: TextAlign.center),
        const SizedBox(height:20),
        SizedBox(width: double.infinity, child: ElevatedButton(onPressed:(){ tried.clear(); _tryPlay(widget.url); }, style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFFFFD700), padding: const EdgeInsets.symmetric(vertical:16)), child: const Text('TENTAR DE NOVO', style: TextStyle(color: Colors.black, fontWeight: FontWeight.bold)))),
        const SizedBox(height:10),
        SizedBox(width: double.infinity, child: ElevatedButton(onPressed:()=> Navigator.pop(context), style: ElevatedButton.styleFrom(backgroundColor: Colors.grey[800], padding: const EdgeInsets.symmetric(vertical:14)), child: const Text('VOLTAR PARA LISTA', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)))),
        const SizedBox(height:20),
        const Text('Dica: LIVE funciona melhor que FILMES/SERIES em .mkv.\nO player interno abre .m3u8 e .mp4 100%.', style: TextStyle(color: Colors.grey, fontSize:10), textAlign: TextAlign.center),
      ])))
      : !ready? Center(child: Column(mainAxisAlignment: MainAxisAlignment.center, children:[ const CircularProgressIndicator(color: Color(0xFFFFD700)), const SizedBox(height:12), Text(status, style: const TextStyle(color: Colors.white, fontSize:12)), const SizedBox(height:6), Text('Tentativa ${tried.length} de ${_candidates().length}', style: const TextStyle(color: Colors.grey, fontSize:10)) ]))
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
            Container(padding: const EdgeInsets.symmetric(horizontal:8, vertical:2), decoration: BoxDecoration(color: const Color(0xFFFFD700), borderRadius: BorderRadius.circular(4)), child: Text(currentUrl.endsWith('.m3u8')? 'HLS': currentUrl.split('.').last.toUpperCase(), style: const TextStyle(color: Colors.black, fontSize:9, fontWeight: FontWeight.bold))),
            const SizedBox(width:8),
            ElevatedButton(onPressed:()=> Navigator.pop(context), style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFFFFD700), padding: const EdgeInsets.symmetric(horizontal:12)), child: const Text('VOLTAR', style: TextStyle(color: Colors.black, fontWeight: FontWeight.bold, fontSize:11))),
          ]),
        ])),
      ]),
    );
  }
}
