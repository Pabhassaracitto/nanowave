class AIService {
  static Future<String> getAIResponse(String prompt, String model) async {
    // Sau này bạn sẽ dán logic gọi API thật vào đây
    await Future.delayed(const Duration(seconds: 1));
    return "Phản hồi từ $model cho câu hỏi: $prompt";
  }
}