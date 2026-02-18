import 'package:supabase_flutter/supabase_flutter.dart';

import 'package:flutter_application_1/features/notifications/models/app_notification.dart';

class NotificationService {
  final SupabaseClient _db;

  NotificationService({SupabaseClient? client})
      : _db = client ?? Supabase.instance.client;

  Future<List<AppNotification>> getMyNotifications({int limit = 50}) async {
    final user = _db.auth.currentUser;
    if (user == null) return [];

    final rows = await _db
        .from('notifications')
        .select()
        .eq('user_id', user.id)
        .order('created_at', ascending: false)
        .limit(limit);

    return (rows as List)
        .map((e) => AppNotification.fromMap(e as Map<String, dynamic>))
        .toList();
  }

  Future<int> getUnreadCount({int cap = 200}) async {
    final user = _db.auth.currentUser;
    if (user == null) return 0;

    final rows = await _db
        .from('notifications')
        .select('id')
        .eq('user_id', user.id)
        .filter('read_at', 'is', null)
        .limit(cap);

    return (rows as List).length;
  }

  Future<void> markRead(String notificationId) async {
    await _db.from('notifications').update({
      'read_at': DateTime.now().toIso8601String(),
    }).eq('id', notificationId);
  }

  Future<void> markAllRead() async {
    final user = _db.auth.currentUser;
    if (user == null) return;

    await _db
        .from('notifications')
        .update({'read_at': DateTime.now().toIso8601String()})
        .eq('user_id', user.id)
        .filter('read_at', 'is', null);

  }
}
