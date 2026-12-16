/// Status pengiriman pesan chat
enum ChatMessageStatus {
  sent,
  error,
}

/// Model pesan dalam sesi Chatbot Diagnosa (F7)
class ChatMessage {
  const ChatMessage({
    required this.id,
    required this.text,
    required this.isUser,
    required this.timestamp,
    this.status = ChatMessageStatus.sent,
  });

  final String id;
  final String text;
  final bool isUser;
  final DateTime timestamp;
  final ChatMessageStatus status;
}
