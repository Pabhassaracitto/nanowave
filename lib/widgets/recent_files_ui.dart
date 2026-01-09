import 'package:flutter/material.dart';

class RecentFilesUI extends StatelessWidget {
  final List<String> recentFiles;
  final Function(int) onFileTap;

  const RecentFilesUI({
    super.key,
    required this.recentFiles,
    required this.onFileTap,
  });

  @override
  Widget build(BuildContext context) {
    if (recentFiles.isEmpty) return const SizedBox.shrink();

    // Dùng GridView để dàn trang theo dạng ô vuông trên Tablet
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Padding(
          padding: EdgeInsets.symmetric(horizontal: 25, vertical: 10),
          child: Text("BÀI HÁT GẦN ĐÂY",
              style: TextStyle(color: Colors.cyanAccent, fontWeight: FontWeight.bold, letterSpacing: 1.2)),
        ),
        Container(
          height: 120, // Chiều cao của khu vực Grid
          padding: const EdgeInsets.symmetric(horizontal: 20),
          child: GridView.builder(
            scrollDirection: Axis.horizontal, // Cuộn ngang
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 1, // 1 hàng ngang
              mainAxisSpacing: 15,
              childAspectRatio: 0.8, // Tỉ lệ ô vuông
            ),
            itemCount: recentFiles.length,
            itemBuilder: (context, index) {
              return InkWell(
                onTap: () => onFileTap(index),
                child: Container(
                  decoration: BoxDecoration(
                    color: Colors.white.withAlpha(15),
                    borderRadius: BorderRadius.circular(15),
                    border: Border.all(color: Colors.white.withAlpha(30)),
                  ),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      const Icon(Icons.audiotrack, color: Colors.cyanAccent, size: 30),
                      const SizedBox(height: 8),
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 8),
                        child: Text(
                          recentFiles[index],
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(fontSize: 11, color: Colors.white70),
                          textAlign: TextAlign.center,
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
    );
  }
}