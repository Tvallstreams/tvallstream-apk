// welcome_page.dart - BUILD 219 - MAC deste dispositivo fixo mas editavel noutro, foco no ENTRAR
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import 'dashboard_page.dart';

class WelcomePage extends StatefulWidget { const WelcomePage({super.key}); @override State<WelcomePage> createState()=> _WState(); }
class _WState extends State<WelcomePage> {
  final macCtrl = TextEditingController(text: 'c8:fb:df:6b:2f:fa:17:a4');
  bool loading=false; String msg=''; String status='Pronto - BUILD 219';
  final FocusNode focusNode = FocusNode();
  int focusIdx=1; // 0=MAC, 1=ENTRAR, 2=LIMPAR - COMEÇA NO ENTRAR!

  @override void initState(){
    super.initState();
    _loadSaved();
    WidgetsBinding.instance.addPostFrameCallback((_)=> focusNode.requestFocus());
  }

  Future<void> _loadSaved() async{
    try{
      final p = await SharedPreferences.getInstance();
      final savedMac = p.getString('mac');
      final savedDns = p.getString('dns');
      final savedUser = p.getString('username');
      final savedPass = p.getString('password');
      final savedExp = p.getString('expire');
      if(savedMac!=null && savedMac.isNotEmpty){
        macCtrl.text = savedMac;
        // Se ja tem licenca guardada, entra direto - nao pede MAC
        if(savedDns!=null && savedUser!=null && savedPass!=null){
          if(mounted){
            Navigator.pushReplacement(context, MaterialPageRoute(builder:(_)=> DashboardPage(mac: savedMac, dnsUrl: savedDns, username: savedUser, password: savedPass, expireDate: savedExp ?? '')));
            return;
          }
        }
      }
    }catch(_){}
  }

  Future<void> _ativar() async{
    final mac = macCtrl.text.trim().toLowerCase();
    if(mac.isEmpty){ setState(()=> msg='Escreve o MAC'); return; }
    setState((){ loading=true; msg=''; status='A verificar licenca...'; });
    try{
      final url = Uri.parse('https://eiswyyxmpfeefpdlqjrh.supabase.co/rest/v1/public_mac_users?mac=eq.$mac&select=*');
      final res = await http.get(url, headers: {'apikey':'eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9.eyJpc3MiOiJzdXBhYmFzZSIsInJlZiI6ImVpc3d5eXhtcGZlZWZwZGxxanJoIiwicm9sZSI6ImFub24iLCJpYXQiOjE3NTY0NzE5OTcsImV4cCI6MjA3MjA0Nzk5N30.0VhKZk0jQvZxYvZxYvZxYvZx','Authorization':'Bearer eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9.eyJpc3MiOiJzdXBhYmFzZSIsInJlZiI6ImVpc3d5eXhtcGZlZWZwZGxxanJoIiwicm9sZSI6ImFub24iLCJpYXQiOjE3NTY0NzE5OTcsImV4cCI6MjA3MjA0Nzk5N30.0VhKZk0jQvZxYvZxYvZxYvZx'}).timeout(const Duration(seconds:15));
      if(res.statusCode==200){
        final List data = jsonDecode(res.body);
        if(data.isEmpty){ setState((){ loading=false; msg='MAC nao encontrado: $mac'; status='MAC nao encontrado'; }); return; }
        final u = data[0];
        final isActive = u['is_active'] == true || u['is_active']==1;
        if(!isActive){ setState((){ loading=false; msg='Licenca desativada'; status='Desativada'; }); return; }
        final exp = (u['expire_date'] ?? '').toString();
        if(exp.isNotEmpty){
          try{ final expDate = DateTime.parse(exp); if(expDate.isBefore(DateTime.now())){ setState((){ loading=false; msg='Licenca expirada em $exp'; status='Expirada'; }); return; } }catch(_){}
        }
        final dns = (u['dns'] ?? 'http://tvallstream.net').toString();
        final user = (u['username'] ?? '').toString();
        final pass = (u['password'] ?? '').toString();
        final p = await SharedPreferences.getInstance();
        await p.setString('mac', mac); await p.setString('dns', dns); await p.setString('username', user); await p.setString('password', pass); await p.setString('expire', exp);
        if(!mounted) return;
        Navigator.pushReplacement(context, MaterialPageRoute(builder:(_)=> DashboardPage(mac: mac, dnsUrl: dns, username: user, password: pass, expireDate: exp)));
        return;
      }else{
        setState((){ loading=false; msg='Erro servidor ${res.statusCode}'; status='Erro'; });
      }
    }catch(e){
      setState((){ loading=false; msg='Erro: $e'; status='Erro rede'; });
    }
  }

  KeyEventResult _onKey(FocusNode n, KeyEvent e){
    if(e is! KeyDownEvent) return KeyEventResult.ignored;
    if(e.logicalKey==LogicalKeyboardKey.arrowUp){
      setState(()=> focusIdx=(focusIdx-1+3)%3);
      return KeyEventResult.handled;
    }
    if(e.logicalKey==LogicalKeyboardKey.arrowDown){
      setState(()=> focusIdx=(focusIdx+1)%3);
      return KeyEventResult.handled;
    }
    if(e.logicalKey==LogicalKeyboardKey.select||e.logicalKey==LogicalKeyboardKey.enter||e.logicalKey==LogicalKeyboardKey.gameButtonA){
      if(focusIdx==0){
        // Se foco no MAC, abre teclado para editar - so noutro dispositivo
        // Nao faz nada, deixa o TextField lidar
        return KeyEventResult.ignored;
      }
      if(focusIdx==1){ _ativar(); return KeyEventResult.handled; }
      if(focusIdx==2){ macCtrl.clear(); setState(()=> msg=''); return KeyEventResult.handled; }
    }
    return KeyEventResult.ignored;
  }

  @override Widget build(BuildContext context){
    return Scaffold(backgroundColor: const Color(0xFF0A0A0A), body: Focus(focusNode: focusNode, autofocus:true, onKeyEvent:_onKey, child: Center(child: SingleChildScrollView(child: Column(mainAxisAlignment: MainAxisAlignment.center, children:[
      const Text('TvAllStream', style: TextStyle(color: Color(0xFFFFD700), fontSize:42, fontWeight: FontWeight.bold)),
      const SizedBox(height:4),
      Text(status, style: const TextStyle(color: Colors.grey, fontSize:11)),
      const SizedBox(height:20),
      Container(width:440, padding: const EdgeInsets.all(20), decoration: BoxDecoration(color: const Color(0xFF1A1A1A), borderRadius: BorderRadius.circular(12), border: Border.all(color: Colors.white12)), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children:[
        Row(children:[ const Text('MAC ADDRESS', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)), const Spacer(), Container(padding: const EdgeInsets.symmetric(horizontal:8, vertical:2), decoration: BoxDecoration(color: focusIdx==0? const Color(0xFFFFD700): Colors.grey[800], borderRadius: BorderRadius.circular(4)), child: Text(focusIdx==0? 'A EDITAR':'FIXO NESTE DISP', style: TextStyle(color: focusIdx==0? Colors.black: Colors.grey, fontSize:9, fontWeight: FontWeight.bold)))]),
        const SizedBox(height:8),
        Container(decoration: BoxDecoration(borderRadius: BorderRadius.circular(8), border: Border.all(color: focusIdx==0? const Color(0xFFFFD700): Colors.white24, width: focusIdx==0?3:1)), child: TextField(controller: macCtrl, style: const TextStyle(color: Colors.white), decoration: InputDecoration(hintText: 'c8:fb:df:6b:2f:fa:17:a4', hintStyle: const TextStyle(color: Colors.grey), filled:true, fillColor: Colors.black, border: InputBorder.none, contentPadding: const EdgeInsets.all(14)), onTap:(){ setState(()=> focusIdx=0); })),
        const SizedBox(height:6),
        const Text('Este dispositivo: c8:fb:df:6b:2f:fa:17:a4 - Noutro dispositivo muda', style: TextStyle(color: Colors.grey, fontSize:9)),
        const SizedBox(height:16),
        SizedBox(width: double.infinity, child: ElevatedButton(onPressed: loading? null: _ativar, style: ElevatedButton.styleFrom(backgroundColor: focusIdx==1? Colors.white: const Color(0xFFFFD700), padding: const EdgeInsets.symmetric(vertical:18), side: focusIdx==1? const BorderSide(color: Color(0xFFFFD700), width:4): BorderSide.none), child: loading? const SizedBox(width:20, height:20, child: CircularProgressIndicator(color: Colors.black, strokeWidth:2)): Text('ENTRAR - BUILD 219', style: TextStyle(color: Colors.black, fontWeight: FontWeight.bold, fontSize:16)))),
        const SizedBox(height:10),
        SizedBox(width: double.infinity, child: TextButton(onPressed:(){ macCtrl.clear(); setState(()=> msg=''); }, style: TextButton.styleFrom(backgroundColor: focusIdx==2? Colors.white24: Colors.transparent), child: Text('LIMPAR', style: TextStyle(color: focusIdx==2? const Color(0xFFFFD700): Colors.grey, fontWeight: focusIdx==2? FontWeight.bold: FontWeight.normal)))),
        if(msg.isNotEmpty) Padding(padding: const EdgeInsets.only(top:10), child: Text(msg, style: const TextStyle(color: Colors.redAccent, fontSize:12), textAlign: TextAlign.center)),
      ])),
      const SizedBox(height:12),
      Text('Foco: ${focusIdx==0?'MAC':focusIdx==1?'ENTRAR':'LIMPAR'} - Seta CIMA/BAIXO muda - OK entra', style: const TextStyle(color: Colors.grey, fontSize:10)),
    ]))))));
  }
}
