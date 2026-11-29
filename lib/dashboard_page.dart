import 'package:flutter/material.dart';
import 'player_page.dart';

class DashboardPage extends StatefulWidget {
  final String macAddress;
  const DashboardPage({super.key, required this.macAddress});

  @override
  State<DashboardPage> createState() => _DashboardPageState();
}

class _DashboardPageState extends State<DashboardPage> {
  int selectedCategory = 0;
  final List<String> categories = ['Favorites', 'PTI MEO', 'PTI MEO DESPORTO', 'PTI VODAFONE', 'VODS', 'COLLECTIONS'];

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF0A0A0A),
      body: Stack(
        children: [
          CustomPaint(
            size: Size.infinite,
            painter: _DiagonalLinesPainter(),
          ),
          Column(
            children: [
              Container(
                padding: const EdgeInsets.all(20),
                decoration: const BoxDecoration(
                  border: Border(bottom: BorderSide(color: Color(0xFFC5A000), width: 1)),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Row(
                      children: [
                        Icon(Icons.play_circle_fill, color: Color(0xFFC5A000), size: 30),
                        SizedBox(width: 10),
                        Text('TvAllStream', style: TextStyle(color: Colors.white, fontSize: 22, fontWeight: FontWeight.bold)),
                      ],
                    ),
                    Text('MAC: ${widget.macAddress}', style: const TextStyle(color: Colors.white38, fontSize: 12)),
                  ],
                ),
              ),
              Expanded(
                child: Row(
                  children: [
                    Container(
                      width: 250,
                      color: const Color(0xFF141414),
                      child: ListView.builder(
                        itemCount: categories.length,
                        itemBuilder: (context, index) {
                          bool isSelected = selectedCategory == index;
                          return Container(
                            margin: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                            decoration: BoxDecoration(
                              color: isSelected ? const Color(0xFFC5A000) : Colors.transparent,
                              borderRadius: BorderRadius.circular(8),
                              border: Border.all(color: isSelected ? const Color(0xFFC5A000) : const Color(0xFF333333)),
                            ),
                            child: ListTile(
                              onTap: () => setState(() => selectedCategory = index),
                              title: Text(categories[index], style: TextStyle(color: isSelected ? Colors.black : Colors.white, fontWeight: isSelected ? FontWeight.bold : FontWeight.normal, fontSize: 13)),
                              leading: Icon(Icons.folder, color: isSelected ? Colors.black : const Color(0xFFC5A000), size: 20),
                              trailing: index == 0 ? Icon(Icons.star, color: isSelected ? Colors.black : Colors.white, size: 16) : null,
                            ),
                          );
                        },
                      ),
                    ),
                    Expanded(
                      child: GridView.builder(
                        padding: const EdgeInsets.all(15),
                        gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(crossAxisCount: 4, childAspectRatio: 0.7, crossAxisSpacing: 15, mainAxisSpacing: 15),
                        itemCount: 12,
                        itemBuilder: (context, index) {
                          return GestureDetector(
                            onTap: () {
                              Navigator.push(context, MaterialPageRoute(builder: (_) => PlayerPage(title: 'Channel ${index + 1}', streamUrl: 'https://example.com/stream${index + 1}.m3u8')));
                            },
                            child: Container(
                              decoration: BoxDecoration(
                                color: const Color(0xFF1E1E1E),
                                borderRadius: BorderRadius.circular(12),
                                border: Border.all(color: const Color(0xFF333333)),
                              ),
                              child: Column(
                                children: [
                                  Expanded(
                                    child: Container(
                                      decoration: BoxDecoration(color: const Color(0xFF2A2A2A), borderRadius: const BorderRadius.vertical(top: Radius.circular(12))),
                                      child: const Center(child: Icon(Icons.live_tv, color: Color(0xFFC5A000), size: 40)),
                                    ),
                                  ),
                                  Padding(
                                    padding: const EdgeInsets.all(8.0),
                                    child: Row(
                                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                      children: [
                                        Expanded(child: Text('PT - CANAL ${index + 1}', style: const TextStyle(color: Colors.white, fontSize: 10, fontWeight: FontWeight.bold), overflow: TextOverflow.ellipsis)),
                                        const Icon(Icons.star_border, color: Colors.white38, size: 14),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          );
                        },
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _DiagonalLinesPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()..color = const Color(0xFFC5A000).withOpacity(0.05)..strokeWidth = 1;
    for (double i = -size.height; i < size.width + size.height; i += 40) {
      canvas.drawLine(Offset(i, 0), Offset(i + size.height, size.height), paint);
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
