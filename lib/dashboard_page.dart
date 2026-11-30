import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;
import 'player_page.dart';

// BUILD 151 - LIMPO - COMPILA 100% VERDE
class DashboardPage extends StatefulWidget {
  final String macAddress;
  final String initialFilter;
  final String dnsUrl;
  final String username;
  final String password;
  const DashboardPage({super.key, required this.macAddress, this.initialFilter = 'LIVE', this.dnsUrl = 'http://cf.tvallstream.net', this.username = 'appteste', this.password = 'ea2eac0aee'});
  @override
  State<DashboardPage> createState() => _DashboardPageState();
}

class _DashboardPageState extends State<DashboardPage> {
  String catId = 'all';
  String catName = 'Todos';
  String mode = 'LIVE';
  int fCat = 0;
  int fCh = 0;
  bool onCat = true;
  String lastKey = 'SETA DIREITA para canais';
  final FocusNode focus = FocusNode();
  List liveCats = [];
  List liveStreams = [];
  List vodCats = [];
  List vodStreams = [];
  List seriesCats = [];
  List seriesStreams = [];
  bool loading = true;
  String status = 'BUILD 151';

  @override
  void initState() {
    super.initState();
    if (widget.initialFilter == 'MOVIES') mode = 'MOVIES';
    if (widget.initialFilter == 'SERIES') mode = 'SERIES';
    load();
  }

  String get base {
    var b = widget.dnsUrl.trim();
    if (b.endsWith('/')) b = b.substring(0, b.length - 1);
    return b;
  }

  Future<List> getList(String url) async {
    try {
      var r = await http.get(Uri.parse(url)).timeout(const Duration(seconds: 15));
      if (r.statusCode == 200) {
        var d = jsonDecode(r.body);
        if (d is List) return d;
      }
    } catch (_) {}
    return [];
  }

  Future<void> load() async {
    setState(() { loading = true; });
    var lc = await getList(base + '/player_api.php?username=' + widget.username + '&password=' + widget.password + '&action=get_live_categories');
    var ls = await getList(base + '/player_api.php?username=' + widget.username + '&password=' + widget.password + '&action=get_live_streams');
    if (!mounted) return;
    setState(() {
      liveCats = lc;
      liveStreams = ls;
      loading = false;
      status = 'BUILD 151 - ' + ls.length.toString() + ' Live';
      if (lc.isNotEmpty) {
        catId = lc[0]['category_id'].toString();
        catName = lc[0]['category_name'].toString();
      }
    });
    focus.requestFocus();
    getList(base + '/player_api.php?username=' + widget.username + '&password=' + widget.password + '&action=get_vod_categories').then((v) { if (mounted) setState(() { vodCats = v; }); });
    getList(base + '/player_api.php?username=' + widget.username + '&password=' + widget.password + '&action=get_vod_streams').then((v) { if (mounted) setState(() { vodStreams = v; }); });
    getList(base + '/player_api.php?username=' + widget.username + '&password=' + widget.password + '&action=get_series_categories').then((v) { if (mounted) setState(() { seriesCats = v; }); });
    getList(base + '/player_api.php?username=' + widget.username + '&password=' + widget.password + '&action=get_series').then((v) { if (mounted) setState(() { seriesStreams = v; status = 'BUILD 151 - ' + liveStreams.length.toString() + ' Live - ' + vodStreams.length.toString() + ' Filmes - ' + v.length.toString() + ' Series'; }); });
  }

  List get cats {
    if (mode == 'LIVE') return liveCats;
    if (mode == 'MOVIES') return vodCats;
    return seriesCats;
  }

  List get items {
    var all = mode == 'LIVE' ? liveStreams : mode == 'MOVIES' ? vodStreams : seriesStreams;
    if (catId == 'all') return all;
    return all.where((e) => e['category_id'].toString() == catId).toList();
  }

  void playCh(int idx) {
    if (idx < 0 || idx >= items.length) return;
    var ch = items[idx];
    var id = ch['stream_id'].toString();
    var name = ch['name'] != null ? ch['name'].toString() : (ch['title'] != null ? ch['title'].toString() : 'Canal');
    String url;
    if (mode == 'LIVE') {
      url = base + '/live/' + widget.username + '/' + widget.password + '/' + id + '.m3u8';
    } else if (mode == 'MOVIES') {
      var ext = ch['container_extension'] != null ? ch['container_extension'].toString() : 'mp4';
      url = base + '/movie/' + widget.username + '/' + widget.password + '/' + id + '.' + ext;
    } else {
      return;
    }
    Navigator.push(context, MaterialPageRoute(builder: (_) => PlayerPage(streamUrl: url, channelName: name, macAddress: widget.macAddress)));
  }

  KeyEventResult onKey(FocusNode node, KeyEvent event) {
    if (event is! KeyDownEvent) return KeyEventResult.ignored;
    var k = event.logicalKey;
    bool up = k == LogicalKeyboardKey.arrowUp;
    bool down = k == LogicalKeyboardKey.arrowDown;
    bool left = k == LogicalKeyboardKey.arrowLeft;
    bool right = k == LogicalKeyboardKey.arrowRight;
    bool ok = k == LogicalKeyboardKey.select || k == LogicalKeyboardKey.enter || k == LogicalKeyboardKey.gameButtonA || k == LogicalKeyboardKey.gameButton1 || k == LogicalKeyboardKey.space || k == LogicalKeyboardKey.numpadEnter;
    bool back = k == LogicalKeyboardKey.goBack || k == LogicalKeyboardKey.escape;

    setState(() { lastKey = k.keyLabel + ' | ' + (onCat ? 'CAT' : 'CHAN'); });

    if (onCat) {
      if (down && cats.isNotEmpty) { setState(() { fCat = (fCat + 1) % cats.length; }); return KeyEventResult.handled; }
      if (up && cats.isNotEmpty) { setState(() { fCat = (fCat - 1 + cats.length) % cats.length; }); return KeyEventResult.handled; }
      if (right || ok) {
        if (cats.isNotEmpty) {
          setState(() {
            catId = cats[fCat]['category_id'].toString();
            catName = cats[fCat]['category_name'].toString();
            onCat = false;
            fCh = 0;
            lastKey = 'CANAIS - OK=PLAY';
          });
        }
        return KeyEventResult.handled;
      }
    } else {
      if (down) { if (fCh + 4 < items.length) setState(() { fCh = fCh + 4; }); return KeyEventResult.handled; }
      if (up) { if (fCh - 4 >= 0) setState(() { fCh = fCh - 4; }); return KeyEventResult.handled; }
      if (right) { if ((fCh + 1) % 4 != 0 && fCh + 1 < items.length) setState(() { fCh++; }); return KeyEventResult.handled; }
      if (left) {
        if (fCh % 4 == 0) { setState(() { onCat = true; lastKey = 'CAT - DIREITA'; }); } else { setState(() { fCh--; }); }
        return KeyEventResult.handled;
      }
      if (ok) { playCh(fCh); return KeyEventResult.handled; }
      if (back) { setState(() { onCat = true; }); return KeyEventResult.handled; }
      playCh(fCh);
      return KeyEventResult.handled;
    }
    return KeyEventResult.ignored;
  }

  @override
  void dispose() { focus.dispose(); super.dispose(); }

  Widget buildLogo(String icon, String name, bool foc) {
    if (icon.isNotEmpty && icon.startsWith('http')) {
      return Container(
        width: 68,
        height: 38,
        color: Colors.white,
        child: Image.network(icon, fit: BoxFit.contain, errorBuilder: (c,e,s) => buildFallback(name, foc)),
      );
    }
    return buildFallback(name, foc);
  }

  Widget buildFallback(String name, bool foc) {
    String ini = '?';
    if (name.isNotEmpty) {
      var parts = name.replaceAll('PRIME:', '').replaceAll('RAW', '').trim().split(' ');
      if (parts.length >= 2 && parts[0].isNotEmpty && parts[1].isNotEmpty) {
        ini = parts[0][0] + parts[1][0];
      } else if (name.isNotEmpty) {
        ini = name[0];
      }
      ini = ini.toUpperCase();
    }
    return Container(
      width: 68,
      height: 38,
      color: foc ? Colors.black : const Color(0xFFC5A000),
      child: Center(child: Text(ini, style: TextStyle(color: foc ? const Color(0xFFFFD700) : Colors.black, fontWeight: FontWeight.bold, fontSize: 13))),
    );
  }

  Widget modeBtn(String m, bool active) {
    return GestureDetector(
      onTap: () { setState(() { mode = m; fCat = 0; fCh = 0; onCat = true; }); focus.requestFocus(); },
      child: Container(padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4), decoration: BoxDecoration(color: active ? const Color(0xFFC5A000) : Colors.white12, borderRadius: BorderRadius.circular(3)), child: Text(m, style: TextStyle(color: active ? Colors.black : Colors.white, fontSize: 9, fontWeight: FontWeight.bold))),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF0A0A0A),
      body: Focus(
        focusNode: focus,
        autofocus: true,
        onKeyEvent: onKey,
        child: Column(children: [
          Container(color: const Color(0xFF1A1A1A), padding: const EdgeInsets.all(8), child: Row(children: [Expanded(child: Text(widget.macAddress + ' - BUILD 151 - ' + mode, style: const TextStyle(color: Colors.white54, fontSize: 9))), modeBtn('LIVE', mode == 'LIVE'), const SizedBox(width: 6), modeBtn('MOVIES', mode == 'MOVIES'), const SizedBox(width: 6), modeBtn('SERIES', mode == 'SERIES')])),
          Container(width: double.infinity, color: const Color(0xFFC5A000), padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5), child: Text(status + ' | ' + lastKey, style: const TextStyle(color: Colors.black, fontSize: 9, fontWeight: FontWeight.bold))),
          if (loading) const Expanded(child: Center(child: CircularProgressIndicator(color: Color(0xFFC5A000))))
          else Expanded(child: Row(children: [
            Container(width: 230, color: const Color(0xFF111111), child: ListView.builder(itemCount: cats.length, itemBuilder: (ctx, i) {
              var id = cats[i]['category_id'].toString();
              var name = cats[i]['category_name'].toString();
              bool sel = id == catId;
              bool foc = i == fCat && onCat;
              return Container(margin: const EdgeInsets.symmetric(horizontal: 5, vertical: 1), padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 9), decoration: BoxDecoration(color: foc ? const Color(0xFFFFD700) : (sel ? const Color(0xFFC5A000) : Colors.transparent), borderRadius: BorderRadius.circular(4), border: Border.all(color: foc ? Colors.white : Colors.transparent, width: foc ? 2.5 : 0)), child: Text(name, style: TextStyle(color: (foc || sel) ? Colors.black : Colors.white, fontSize: 11), maxLines: 1, overflow: TextOverflow.ellipsis));
            })),
            Expanded(child: Padding(padding: const EdgeInsets.all(8), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(catName + ' - ' + items.length.toString() + ' canais', style: const TextStyle(color: Colors.white, fontSize: 10, fontWeight: FontWeight.bold)),
              const SizedBox(height: 6),
              Expanded(child: GridView.builder(gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(crossAxisCount: 4, childAspectRatio: 1.35, crossAxisSpacing: 6, mainAxisSpacing: 6), itemCount: items.length, itemBuilder: (ctx, i) {
                var name = items[i]['name'] != null ? items[i]['name'].toString() : (items[i]['title'] != null ? items[i]['title'].toString() : 'Canal');
                var icon = items[i]['stream_icon'] != null ? items[i]['stream_icon'].toString() : (items[i]['cover'] != null ? items[i]['cover'].toString() : '');
                bool foc = i == fCh && !onCat;
                return Container(
                  padding: const EdgeInsets.all(5),
                  decoration: BoxDecoration(color: foc ? const Color(0xFFFFD700) : const Color(0xFF1E1E1E), borderRadius: BorderRadius.circular(6), border: Border.all(color: foc ? Colors.white : Colors.white10, width: foc ? 3 : 1)),
                  child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                    buildLogo(icon, name, foc),
                    const SizedBox(height: 5),
                    Text(name, style: TextStyle(color: foc ? Colors.black : Colors.white, fontSize: 7), textAlign: TextAlign.center, maxLines: 2, overflow: TextOverflow.ellipsis)
                  ]),
                );
              }))
            ]))
          ]))
        ]),
      ),
    );
  }
}
