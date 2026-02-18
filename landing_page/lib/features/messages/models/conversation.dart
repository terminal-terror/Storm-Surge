// lib/features/messages/models/conversation.dart
//
// NOTE: Kept filename as `conversation.dart` to avoid churn, but this model
// now represents rows from `public.chat_threads`.
//
// Expected schema:
// - id uuid
// - request_id uuid (nullable)
// - homeowner_id uuid (nullable)
// - contractor_id uuid (nullable)
// - created_at timestamp (nullable)

class ChatThread {
  final String id;
  final String? requestId;
  /// Convenience: the job/request title (resolved client-side from `repair_requests.title`).
  final String? requestTitle;
  final String? homeownerId;
  final String? contractorId;
  final DateTime createdAt;

  // UI helpers (computed client-side)
  final String? lastMessagePreview;
  final DateTime? lastMessageAt;
  final String? lastMessageSenderId;

  const ChatThread({
    required this.id,
    required this.requestId,
    this.requestTitle,
    required this.homeownerId,
    required this.contractorId,
    required this.createdAt,
    this.lastMessagePreview,
    this.lastMessageAt,
    this.lastMessageSenderId,
  });

  static ChatThread fromRow(
    Map<String, dynamic> row, {
    String? lastMessagePreview,
    DateTime? lastMessageAt,
    String? lastMessageSenderId,
    String? requestTitle,
  }) {
    final createdRaw = row['created_at'];
    final createdAt = createdRaw == null
        ? DateTime.now()
        : DateTime.parse(createdRaw.toString());

    return ChatThread(
      id: row['id'].toString(),
      requestId: row['request_id']?.toString(),
      requestTitle: requestTitle,
      homeownerId: row['homeowner_id']?.toString(),
      contractorId: row['contractor_id']?.toString(),
      createdAt: createdAt,
      lastMessagePreview: lastMessagePreview,
      lastMessageAt: lastMessageAt,
      lastMessageSenderId: lastMessageSenderId,
    );
  }
}
