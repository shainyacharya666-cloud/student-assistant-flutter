class ChatMessage {
  const ChatMessage({
    required this.id,
    required this.text,
    required this.isUser,
    required this.timestamp,
    this.isStreaming = false,
    this.errorMessage,
    this.replyToId,
  });

  final String id;
  final String text;
  final bool isUser;
  final DateTime timestamp;
  final bool isStreaming;
  final String? errorMessage;
  final String? replyToId;

  ChatMessage copyWith({
    String? text,
    bool? isStreaming,
    String? errorMessage,
    bool clearError = false,
  }) {
    return ChatMessage(
      id: id,
      text: text ?? this.text,
      isUser: isUser,
      timestamp: timestamp,
      isStreaming: isStreaming ?? this.isStreaming,
      errorMessage: clearError ? null : errorMessage ?? this.errorMessage,
      replyToId: replyToId,
    );
  }
}
