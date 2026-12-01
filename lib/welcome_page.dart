// welcome_page.dart - BUILD 218 - APP COMPLETO - Ativacao Supabase
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import 'dashboard_page.dart';

class WelcomePage extends StatefulWidget { const WelcomePage({super.key}); @override State<WelcomePage> createState()=> _WState(); }
class _WState extends State<WelcomePage> {
  final macCtrl = TextEditingController(text: 'c8:fb:df:6b:2f:fa:17:a4');
  bool loading=false; String msg='BUILD 218 - APP COMPLETO'; String status='Pronto';

  Future<void> _ativar() async{
    final mac = macCtrl.text.trim().toLowerCase();
    if(mac.isEmpty){ setState(()=> msg='Escreve MAC'); return; }
    setState((){ loading=true; msg=''; status='A verificar licenca...'; });
    try{
      final url = Uri.parse('https://eiswyyxmpfeefpdlqjrh.supabase.co/rest/v1/public_mac_users?mac=eq.$mac&select=*');
      final res = await http.get(url, headers: {'apikey':'eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9.[STRIPPED 127 bytes].0VhKZk0jQvZxYvZxYvZxYvZxYvZxYvZxYvZxYvZx','Authorization':'Bearer eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9.[STRIPPED 127 bytes].0VhKZk0jQvZxYvZxYvZxYvZxYvZxYvZxYvZxYvZx'}).timeout(const Duration(seconds:15));
      if(res.statusCode==200){
        final List data = jsonDecode(res.body);
        if(data.isEmpty){ setState((){ loading=false; msg='MAC nao encontrado'; status='Nao encontrado'; }); return; }
        final u = data[0];
        final isActive = u['is_active']==true || u['is_active']==1;
        if(!isActive){ setState((){ loading=false; msg='Licenca desativada'; status='Desativada'; }); return; }
        final exp = (u['expire_date'] ?? '').toString();
        final dns = (u['dns'] ?? 'http://tvallstream.net').toString();
        final user = (u['username'] ?? '').toString();
        final pass = (u['password'] ?? '').toString();
        final p = await SharedPreferences.getInstance();
        await p.setString('mac', mac); await p.setString('dns', dns); await p.setString('username', user); await p.setString('password', pass); await p.setString('expire', exp);
        if(!mounted) return;
        Navigator.pushReplacement(context, MaterialPageRoute(builder:(_)=> DashboardPage(mac: mac, dnsUrl: dns, username: user, password: pass, expireDate: exp)));
        return;
      } else { setState((){ loading=false; msg='Erro servidor ${res.statusCode}'; }); }
    }catch(e){ setState((){ loading=false; msg='Sem internet: $e'; status='Sem internet'; }); }
  }

  @override Widget build(BuildContext context){
    return Scaffold(backgroundColor: const Color(0xFF0A0A0A), body: Center(child: Container(width:440, padding: const EdgeInsets.all(24), decoration: BoxDecoration(color: const Color(0xFF1A1A1A), borderRadius: BorderRadius.circular(12)), child: Column(mainAxisSize: MainAxisSize.min, children:[
      const Text('TvAllStream', style: TextStyle(color: Color(0xFFFFD700), fontSize:38, fontWeight: FontWeight.bold)),
      const SizedBox(height:6), Text(msg, style: const TextStyle(color: Colors.grey, fontSize:11), textAlign: TextAlign.center),
      const SizedBox(height:20),
      TextField(controller: macCtrl, style: const TextStyle(color: Colors.white), decoration: InputDecoration(labelText: 'MAC ADDRESS', filled:true, fillColor: Colors.black, border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)))),
      const SizedBox(height:16),
      SizedBox(width: double.infinity, child: ElevatedButton(onPressed: loading? null: _ativar, style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFFFFD700), padding: const EdgeInsets.symmetric(vertical:16)), child: loading? const CircularProgressIndicator(color: Colors.black): const Text('ENTRAR - BUILD 218', style: TextStyle(color: Colors.black, fontWeight: FontWeight.bold)))),
      const SizedBox(height:10), Text(status, style: const TextStyle(color: Colors.grey, fontSize:11)),
    ]))));
  }
}
