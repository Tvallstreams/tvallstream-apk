import 'package:flutter/material.dart';

void main() {
  runApp(const MaterialApp(
    debugShowCheckedModeBanner: false,
    home: Scaffold(
      backgroundColor: Color(0xFF0A0A0A),
      body: Center(
        child: Text('TvAllStream OK', style: TextStyle(color: Colors.white, fontSize: 24)),
      ),
    ),
  ));
}
