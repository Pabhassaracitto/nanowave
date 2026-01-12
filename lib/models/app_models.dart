import 'dart:core';

// Khuôn mẫu cho các điểm đánh dấu trên sóng nhạc
class MarkerPoint {
  Duration time; // Thời gian của mốc
  String name;   // Tên mốc (ví dụ: "Đoạn điệp khúc")

  MarkerPoint({required this.time, required this.name});

  // Chuyển đối tượng thành JSON để lưu vào bộ nhớ máy
  Map toJson() => {'time': time.inMilliseconds, 'name': name};
}

// Khuôn mẫu cho từng dòng lời nhạc
class LyricLine {
  Duration time; // Thời gian dòng đó xuất hiện
  String text;   // Nội dung chữ

  LyricLine({required this.time, required this.text});

  Map toJson() => {'time': time.inMilliseconds, 'text': text};
}