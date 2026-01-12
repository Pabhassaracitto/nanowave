import 'package:flutter/material.dart';

class AIChatSheet extends StatefulWidget {
  final String selectedModel;
  // Truyền thêm context nếu muốn AI biết bạn đang nghe đoạn nhạc nào
  const AIChatSheet({super.key, required this.selectedModel});

  @override
  State<AIChatSheet> createState() => _AIChatSheetState();
}

class _AIChatSheetState extends State<AIChatSheet> {
  final TextEditingController _chatController = TextEditingController();
  final List<Map<String, String>> chatMessages = [];

  void _handleSendMessage() {
    String question = _chatController.text.trim();
    if (question.isEmpty) return;

    setState(() {
      chatMessages.add({"role": "user", "text": question});
    });
    _chatController.clear();

    // Giả lập phản hồi từ AI
    Future.delayed(const Duration(seconds: 1), () {
      if (mounted) {
        setState(() {
          chatMessages.add({
            "role": "ai",
            "text": "Tôi là ${widget.selectedModel}. Bạn cần giải thích gì về đoạn âm thanh này?"
          });
        });
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      // Giúp khung chat đẩy lên khi bàn phím xuất hiện
      padding: EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom),
      child: Container(
        height: MediaQuery.of(context).size.height * 0.6,
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: Colors.grey[900],
          borderRadius: const BorderRadius.vertical(top: Radius.circular(20)),
        ),
        child: Column(
          children: [
            // Thanh tiêu đề
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text("Hỏi đáp cùng ${widget.selectedModel}",
                    style: const TextStyle(color: Colors.cyanAccent, fontWeight: FontWeight.bold)),
                IconButton(icon: const Icon(Icons.close), onPressed: () => Navigator.pop(context)),
              ],
            ),
            const Divider(color: Colors.white10),
            // Danh sách tin nhắn
            Expanded(
              child: ListView.builder(
                itemCount: chatMessages.length,
                itemBuilder: (context, i) => _buildChatBubble(chatMessages[i]),
              ),
            ),
            // Ô nhập liệu
            Padding(
              padding: const EdgeInsets.only(top: 8.0),
              child: TextField(
                controller: _chatController,
                autofocus: true,
                decoration: InputDecoration(
                  hintText: "Nhập câu hỏi...",
                  filled: true,
                  fillColor: Colors.white.withOpacity(0.05),
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                  suffixIcon: IconButton(
                    icon: const Icon(Icons.send, color: Colors.cyanAccent),
                    onPressed: _handleSendMessage,
                  ),
                ),
                onSubmitted: (_) => _handleSendMessage(),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildChatBubble(Map<String, String> msg) {
    bool isAI = msg['role'] == 'ai';
    return Align(
      alignment: isAI ? Alignment.centerLeft : Alignment.centerRight,
      child: Container(
        margin: const EdgeInsets.symmetric(vertical: 4),
        padding: const EdgeInsets.all(12),
        constraints: BoxConstraints(maxWidth: MediaQuery.of(context).size.width * 0.7),
        decoration: BoxDecoration(
          color: isAI ? Colors.blueGrey[800] : Colors.cyan[900],
          borderRadius: BorderRadius.only(
            topLeft: const Radius.circular(12),
            topRight: const Radius.circular(12),
            bottomLeft: Radius.circular(isAI ? 0 : 12),
            bottomRight: Radius.circular(isAI ? 12 : 0),
          ),
        ),
        child: Text(msg['text'] ?? "", style: const TextStyle(fontSize: 14)),
      ),
    );
  }
}