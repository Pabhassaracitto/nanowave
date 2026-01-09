import 'package:flutter/material.dart';

class LoopManagerUI extends StatelessWidget {
  // --- CÁC THAM SỐ NHẬN TỪ MAIN ---
  final Duration? start;    // Thời điểm A (bắt đầu lặp)
  final Duration? end;      // Thời điểm B (kết thúc lặp)
  final VoidCallback onSetA; // Hàm khi bấm nút A
  final VoidCallback onSetB; // Hàm khi bấm nút B
  final VoidCallback onClear;// Hàm khi bấm nút Reset

  const LoopManagerUI({
    super.key,
    required this.start,
    required this.end,
    required this.onSetA,
    required this.onSetB,
    required this.onClear,
  });

  // Hàm phụ trợ để biến đổi số giây thành định dạng phút:giây (02:15)
  String _formatDuration(Duration? duration) {
    if (duration == null) return "--:--";
    String twoDigits(int n) => n.toString().padLeft(2, "0");
    String minutes = twoDigits(duration.inMinutes.remainder(60));
    String seconds = twoDigits(duration.inSeconds.remainder(60));
    return "$minutes:$seconds";
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 10),
      margin: const EdgeInsets.symmetric(horizontal: 20),
      decoration: BoxDecoration(
        color: Colors.white.withAlpha(15),
        borderRadius: BorderRadius.circular(15),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceEvenly,
        children: [
          // --- NÚT THIẾT LẬP ĐIỂM A ---
          _buildLoopBtn(
            label: "SET A",
            time: _formatDuration(start),
            color: Colors.greenAccent,
            onTap: onSetA,
            isActive: start != null,
          ),

          // --- NÚT XÓA LẶP (RESET) ---
          IconButton(
            icon: const Icon(Icons.refresh, color: Colors.white60),
            onPressed: onClear,
            tooltip: "Xóa đoạn lặp",
          ),

          // --- NÚT THIẾT LẬP ĐIỂM B ---
          _buildLoopBtn(
            label: "SET B",
            time: _formatDuration(end),
            color: Colors.redAccent,
            onTap: onSetB,
            isActive: end != null,
          ),
        ],
      ),
    );
  }

  // Widget con để tạo cấu trúc nút: Chữ -> Thời gian
  Widget _buildLoopBtn({
    required String label,
    required String time,
    required Color color,
    required VoidCallback onTap,
    required bool isActive
  }) {
    return InkWell(
      onTap: onTap,
      child: Column(
        children: [
          Text(label, style: TextStyle(color: color, fontWeight: FontWeight.bold, fontSize: 12)),
          const SizedBox(height: 4),
          Text(
              time,
              style: TextStyle(
                  color: isActive ? Colors.white : Colors.white38,
                  fontSize: 18,
                  fontFamily: 'monospace' // Dùng font đơn cách để con số không bị nhảy khi đổi
              )
          ),
        ],
      ),
    );
  }
}