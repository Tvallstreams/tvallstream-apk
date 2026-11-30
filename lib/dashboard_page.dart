import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;
import 'player_page.dart';

// BUILD 154 - VOLTA A PRIMEIRA VERSAO QUE FUNCIONAVA - COM LOGOS + COMANDO + PLAYER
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
  List liveCats = [];
  List liveStreams = [];
  bool loading = true;
  String info = 'BUILD 154 - ORIGINAL COM LOGOS';

  @override
  void initState() {
    super.initState();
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
    setState(() { loading = true; info = 'BUILD 154 - A carregar...'; });
    var lc = await getList(base + '/player_api.php?username=' + widget.username + '&password=' + widget.password + '&action=get_live_categories');
    var ls = await getList(base + '/player_api.php?username=' + widget.username + '&password=' + widget.password + '&action=get_live_streams');
    if (!mounted) return;
    setState(() {
      liveCats = lc;
      liveStreams = ls;
      loading = false;
      info = 'BUILD 154 - ' + ls.length.toString() + ' canais - OK funciona como 1a vez';
      if (lc.isNotEmpty) {
        catId = lc[0]['category_id'].toString();
        catName = lc[0]['category_name'].toString();
      }
    });
  }

  List get items {
    if (catId == 'all') return liveStreams;
    return liveStreams.where((e) => e['category_id'].toString() == catId).toList();
  }

  void playCh(int idx) {
    if (idx < 0 || idx >= items.length) return;
    var ch = items[idx];
    var id = ch['stream_id'].toString();
    var name = ch['name'] != null ? ch['name'].toString() : 'Canal';
    String url = base + '/live/' + widget.username + '/' + widget.password + '/' + id + '.m3u8';
    Navigator.push(context, MaterialPageRoute(builder: (_) => PlayerPage(streamUrl: url, channelName: name, macAddress: widget.macAddress)));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF0A0A0A),
      body: Column(children: [
        Container(width: double.infinity, color: const Color(0xFF1A1A1A), padding: const EdgeInsets.all(10), child: Text(widget.macAddress + ' - BUILD 154 - ' + info, style: const TextStyle(color: Colors.white, fontSize: 11))),
        Container(width: double.infinity, color: const Color(0xFFC5A000), padding: const EdgeInsets.all(6), child: Text(catName + ' - ' + items.length.toString() + ' canais - Use comando Xiaomi: setas + OK', style: const TextStyle(color: Colors.black, fontSize: 10, fontWeight: FontWeight.bold))),
        if (loading) const Expanded(child: Center(child: CircularProgressIndicator(color: Color(0xFFC5A000))))
        else Expanded(child: Row(children: [
          Container(
            width: 240,
            color: const Color(0xFF111111),
            child: ListView.builder(
              itemCount: liveCats.length,
              itemBuilder: (ctx, i) {
                var id = liveCats[i]['category_id'].toString();
                var name = liveCats[i]['category_name'].toString();
                bool sel = id == catId;
                return Focus(
                  onKeyEvent: (node, event) {
                    if (event is KeyDownEvent && (event.logicalKey == LogicalKeyboardKey.select || event.logicalKey == LogicalKeyboardKey.enter || event.logicalKey == LogicalKeyboardKey.arrowRight)) {
                      setState(() { catId = id; catName = name; });
                      return KeyEventResult.handled;
                    }
                    return KeyEventResult.ignored;
                  },
                  child: Builder(builder: (ctx) {
                    bool hasFocus = Focus.of(ctx).hasFocus;
                    return GestureDetector(
                      onTap: () { setState(() { catId = id; catName = name; }); },
                      child: Container(
                        margin: const EdgeInsets.all(3),
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(color: hasFocus ? const Color(0xFFFFD700) : (sel ? const Color(0xFFC5A000) : const Color(0xFF1E1E1E)), border: Border.all(color: hasFocus ? Colors.white : Colors.transparent, width: hasFocus ? 2 : 0)),
                        child: Text(name, style: TextStyle(color: (hasFocus || sel) ? Colors.black : Colors.white, fontSize: 11, fontWeight: hasFocus ? FontWeight.bold : FontWeight.normal)),
                      ),
                    );
                  }),
                );
              },
            ),
          ),
          Expanded(
            child: GridView.builder(
              padding: const EdgeInsets.all(8),
              gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(crossAxisCount: 4, childAspectRatio: 1.1, crossAxisSpacing: 8, mainAxisSpacing: 8),
              itemCount: items.length,
              itemBuilder: (ctx, i) {
                var ch = items[i];
                var name = ch['name'] != null ? ch['name'].toString() : 'Canal';
                var icon = ch['stream_icon'] != null ? ch['stream_icon'].toString() : '';
                return Focus(
                  autofocus: i == 0,
                  onKeyEvent: (node, event) {
                    if (event is KeyDownEvent && (event.logicalKey == LogicalKeyboardKey.select || event.logicalKey == LogicalKeyboardKey.enter || event.logicalKey == LogicalKeyboardKey.gameButtonA)) {
                      playCh(i);
                      return KeyEventResult.handled;
                    }
                    return KeyEventResult.ignored;
                  },
                  child: Builder(builder: (ctx) {
                    bool hasFocus = Focus.of(ctx).hasFocus;
                    return GestureDetector(
                      onTap: () { playCh(i); },
                      child: Container(
                        decoration: BoxDecoration(color: hasFocus ? const Color(0xFFFFD700) : const Color(0xFF1E1E1E), borderRadius: BorderRadius.circular(8), border: Border.all(color: hasFocus ? Colors.white : Colors.white10, width: hasFocus ? 3 : 1), boxShadow: hasFocus ? [BoxShadow(color: const Color(0xFFFFD700).withOpacity(0.6), blurRadius: 10)] : []),
                        child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                          Container(
                            width: 70,
                            height: 40,
                            decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(6)),
                            child: icon.isNotEmpty && icon.startsWith('http') ? ClipRRect(borderRadius: BorderRadius.circular(6), child: Image.network(icon, fit: BoxFit.contain, errorBuilder: (c,e,s) => Center(child: Text(name.isNotEmpty ? name[0].toUpperCase() : 'P', style: const TextStyle(color: Colors.black, fontWeight: FontWeight.bold, fontSize: 18))))) : Center(child: Text(name.isNotEmpty ? name[0].toUpperCase() : 'P', style: const TextStyle(color: Colors.black, fontWeight: FontWeight.bold, fontSize: 18))),
                          ),
                          const SizedBox(height: 6),
                          Padding(padding: const EdgeInsets.symmetric(horizontal: 4), child: Text(name, style: TextStyle(color: hasFocus ? Colors.black : Colors.white, fontSize: 8, fontWeight: hasFocus ? FontWeight.bold : FontWeight.normal), textAlign: TextAlign.center, maxLines: 2, overflow: TextOverflow.ellipsis)),
                        ]),
                      ),
                    );
                  }),
                );
              },
            ),
          )
        ]))
      ]),
    );
  }
}
