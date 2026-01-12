import 'package:flutter/material.dart';
import 'package:google_generative_ai/google_generative_ai.dart';

class AIChatSheet extends StatefulWidget {
  final String selectedModel; // Model AI người dùng chọn
  final String lyricsContext; // Toàn bộ lời nhạc để AI đọc làm ngữ cảnh

  const AIChatSheet({
    super.key,
    required this.selectedModel,
    required this.lyricsContext
  });

  @override
  State<AIChatSheet> createState() => _AIChatSheetState();
}

class _AIChatSheetState extends State<AIChatSheet> {
  final TextEditingController _chatController = TextEditingController();
  final List<Map<String, String>> chatMessages = []; // Danh sách tin nhắn chat
  bool _isLoading = false; // Biến kiểm tra AI đang trả lời hay không

  // API Key bạn đã cung cấp
  final String _apiKey = "AIzaSyCPCEoaaFR8edACWgENIYuC8A-Fmjitrbg";

  Future<void> _handleSendMessage() async {
    String question = _chatController.text.trim();
    if (question.isEmpty || _isLoading) return;

    setState(() {
      chatMessages.add({"role": "user", "text": question});
      _isLoading = true;
    });
    _chatController.clear();

    try {
      // 1. Khởi tạo Model với cấu hình an toàn hơn cho bản 0.4.x
      final model = GenerativeModel(
        model: 'gemini-1.5-flash', // Dùng tên chuẩn này
        apiKey: _apiKey,
      );

      // 2. Tạo nội dung chat (Đảm bảo không dùng ký tự lạ trong context)
      final prompt = "Ngữ cảnh lời nhạc:\n${widget.lyricsContext}\n\nCâu hỏi của tôi: $question";
      final content = [Content.text(prompt)];

      // 3. Gọi API
      final response = await model.generateContent(content);

      if (response.text != null) {
        setState(() {
          chatMessages.add({"role": "ai", "text": response.text!});
        });
      } else {
        throw "AI phản hồi trống (có thể do vi phạm an toàn nội dung)";
      }
    } catch (e) {
      debugPrint("AI ERROR DETAIL: $e");
      setState(() {
        chatMessages.add({
          "role": "ai",
          "text": "Lỗi: $e\n\nMẹo: Hãy kiểm tra xem API Key của bạn đã được kích hoạt Gemini 1.5 Flash trong Google AI Studio chưa nhé!"
        });
      });
    } finally {
      setState(() => _isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      // Giúp đẩy khung chat lên khi bàn phím điện thoại hiện ra
      padding: EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom),
      child: Container(
        height: MediaQuery.of(context).size.height * 0.7,
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: Colors.grey[900],
          borderRadius: const BorderRadius.vertical(top: Radius.circular(25)),
        ),
        child: Column(
          children: [
            // Tiêu đề
            Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
              Text("Gia sư AI (${widget.selectedModel})", style: const TextStyle(color: Colors.cyanAccent, fontWeight: FontWeight.bold)),
              IconButton(icon: const Icon(Icons.close), onPressed: () => Navigator.pop(context)),
            ]),
            const Divider(color: Colors.white10),
            // Vùng hiển thị tin nhắn
            Expanded(
              child: ListView.builder(
                itemCount: chatMessages.length,
                itemBuilder: (context, i) {
                  bool isAI = chatMessages[i]['role'] == 'ai';
                  return Align(
                    alignment: isAI ? Alignment.centerLeft : Alignment.centerRight,
                    child: Container(
                      margin: const EdgeInsets.symmetric(vertical: 5),
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: isAI ? Colors.blueGrey[800] : Colors.cyan[900],
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Text(chatMessages[i]['text'] ?? ""),
                    ),
                  );
                },
              ),
            ),
            // Ô nhập liệu
            if (_isLoading) const LinearProgressIndicator(),
            TextField(
              controller: _chatController,
              decoration: InputDecoration(
                hintText: "Hỏi AI về bài học...",
                suffixIcon: IconButton(icon: const Icon(Icons.send, color: Colors.cyanAccent), onPressed: _handleSendMessage),
              ),
              onSubmitted: (_) => _handleSendMessage(),
            ),
          ],
        ),
      ),
    );
  }
}