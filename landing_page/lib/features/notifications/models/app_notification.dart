class AppNotification {
  final String id;
  final String userId;
  final String type;
  final String title;
  final String body;
  final Map<String, dynamic> data;
  final DateTime createdAt;
  final DateTime? readAt;

  AppNotification({
    required this.id,
    required this.userId,
    required this.type,
    required this.title,
    required this.body,
    required this.data,
    required this.createdAt,
    required this.readAt,
  });

  static DateTime _parseTs(dynamic v) {
    if (v == null) return DateTime.now();
    return DateTime.tryParse(v.toString()) ?? DateTime.now();
  }

  factory AppNotification.fromMap(Map<String, dynamic> row) {
    final raw = row['data'];
    final data = (raw is Map<String, dynamic>)
        ? raw
        : (raw is Map)
            ? Map<String, dynamic>.from(raw)
            : <String, dynamic>{};

    return AppNotification(
      id: row['id']?.toString() ?? '',
      userId: row['user_id']?.toString() ?? '',
      type: (row['type'] ?? 'generic').toString(),
      title: (row['title'] ?? '').toString(),
      body: (row['body'] ?? '').toString(),
      data: data,
      createdAt: _parseTs(row['created_at']),
      readAt: row['read_at'] == null ? null : _parseTs(row['read_at']),
    );
  }
}
