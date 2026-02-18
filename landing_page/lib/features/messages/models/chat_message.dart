// lib/features/messages/models/chat_message.dart
//
// Represents a single chat message in `public.chat_messages`.
//
// Expected schema:
// - id uuid
// - thread_id uuid
// - sender_id uuid
// - message text
// - created_at timestamp (nullable, default recommended)

class ChatMessage {
  final String id;
  final String threadId;
  final String senderId;
  final String senderName; // resolved via join to profiles for UI
  final String message;
  final DateTime createdAt;

  const ChatMessage({
    required this.id,
    required this.threadId,
    required this.senderId,
    required this.senderName,
    required this.message,
    required this.createdAt,
  });

  static ChatMessage fromRow(Map<String, dynamic> row) {
    // When selecting with a joined profile, we expect sender_profile.full_name.
    final senderProfile = row['sender_profile'];
    final senderName = (senderProfile is Map<String, dynamic>)
        ? (senderProfile['full_name']?.toString() ?? 'Unknown')
        : 'Unknown';

    final createdRaw = row['created_at'];
    DateTime createdAt;
    if (createdRaw == null) {
      createdAt = DateTime.now();
    } else {
      createdAt = DateTime.parse(createdRaw.toString());
    }

    return ChatMessage(
      id: row['id'].toString(),
      threadId: row['thread_id'].toString(),
      senderId: row['sender_id'].toString(),
      senderName: senderName,
      message: row['message']?.toString() ?? '',
      createdAt: createdAt,
    );
  }
}
