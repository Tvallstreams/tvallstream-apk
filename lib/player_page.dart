import 'package:flutter/material.dart';

class PlayerPage extends StatelessWidget {
  final String title;
  final String streamUrl;
  final String? poster;

  const PlayerPage({
    super.key,
    required this.title,
    required this.streamUrl,
    this.poster,
  });

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF0A0A0A),
      appBar: AppBar(
        backgroundColor: const Color(0xFF0A0A0A),
        iconTheme: const IconThemeData(color: Colors.white),
        title: Text(title, style: const TextStyle(color: Colors.white)),
      ),
      body: Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            // Sem const aqui - corrige erro Not a constant expression
            Container(
              width: 120,
              height: 120,
              decoration: BoxDecoration(
                color: const Color(0xFFC5A000),
                borderRadius: BorderRadius.circular(20),
              ),
              child: const Icon(Icons.play_circle_fill, size: 80, color: Colors.black),
            ),
            const SizedBox(height: 30),
            Text(title, style: const TextStyle(color: Colors.white, fontSize: 22, fontWeight: FontWeight.bold), textAlign: TextAlign.center),
            const SizedBox(height: 10),
            Text(streamUrl, style: const TextStyle(color: Colors.white38, fontSize: 12), textAlign: TextAlign.center),
            const SizedBox(height: 30),
            ElevatedButton.icon(
              onPressed: () {},
              style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFFC5A000), foregroundColor: Colors.black, padding: const EdgeInsets.symmetric(horizontal: 30, vertical: 15)),
              icon: const Icon(Icons.play_arrow),
              label: const Text('PLAY', style: TextStyle(fontWeight: FontWeight.bold)),
            ),
          ],
        ),
      ),
    );
  }
}
