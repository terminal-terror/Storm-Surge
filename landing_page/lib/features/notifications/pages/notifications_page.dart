import 'package:flutter/material.dart';

import 'package:flutter_application_1/features/notifications/data/notification_service.dart';
import 'package:flutter_application_1/features/notifications/models/app_notification.dart';

class NotificationsPage extends StatefulWidget {
  const NotificationsPage({super.key});

  @override
  State<NotificationsPage> createState() => _NotificationsPageState();
}

class _NotificationsPageState extends State<NotificationsPage> {
  final _service = NotificationService();

  bool _loading = true;
  String? _error;
  List<AppNotification> _items = [];

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });

    try {
      final items = await _service.getMyNotifications(limit: 80);
      if (!mounted) return;
      setState(() {
        _items = items;
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.toString();
        _loading = false;
      });
    }
  }

  IconData _iconFor(AppNotification n) {
    switch (n.type) {
      case 'message':
        return Icons.chat_bubble;
      case 'job_accepted':
        return Icons.check_circle;
      case 'job_completed':
        return Icons.verified;
      default:
        return Icons.notifications;
    }
  }

  Future<void> _markRead(AppNotification n) async {
    if (n.readAt != null) return;
    try {
      await _service.markRead(n.id);
      if (!mounted) return;
      setState(() {
        _items = _items
            .map((x) => x.id == n.id
                ? AppNotification(
                    id: x.id,
                    userId: x.userId,
                    type: x.type,
                    title: x.title,
                    body: x.body,
                    data: x.data,
                    createdAt: x.createdAt,
                    readAt: DateTime.now(),
                  )
                : x)
            .toList();
      });
    } catch (_) {}
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: RefreshIndicator(
        onRefresh: _load,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Row(
              children: [
                const Text(
                  'Notifications',
                  style: TextStyle(fontSize: 22, fontWeight: FontWeight.w600),
                ),
                const Spacer(),
                TextButton.icon(
                  onPressed: () async {
                    try {
                      await _service.markAllRead();
                      await _load();
                    } catch (_) {}
                  },
                  icon: const Icon(Icons.done_all),
                  label: const Text('Mark all read'),
                ),
              ],
            ),
            const SizedBox(height: 8),
            if (_loading)
              const Padding(
                padding: EdgeInsets.only(top: 32),
                child: Center(child: CircularProgressIndicator()),
              )
            else if (_error != null)
              Padding(
                padding: const EdgeInsets.only(top: 24),
                child: Text(
                  'Could not load notifications.\n\n$_error',
                  style: TextStyle(color: Theme.of(context).colorScheme.error),
                ),
              )
            else if (_items.isEmpty)
              const Padding(
                padding: EdgeInsets.only(top: 24),
                child: Text('No notifications yet.'),
              )
            else
              ..._items.map(
                (n) => Card(
                  elevation: 0,
                  child: ListTile(
                    leading: Icon(_iconFor(n)),
                    title: Text(
                      n.title.isEmpty ? 'Notification' : n.title,
                      style: TextStyle(
                        fontWeight:
                            n.readAt == null ? FontWeight.w600 : FontWeight.w400,
                      ),
                    ),
                    subtitle: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        if (n.body.isNotEmpty) Text(n.body),
                        const SizedBox(height: 4),
                        Text(
                          _prettyTime(n.createdAt),
                          style: Theme.of(context).textTheme.bodySmall,
                        ),
                      ],
                    ),
                    trailing: n.readAt == null
                        ? const Icon(Icons.circle, size: 10)
                        : null,
                    onTap: () => _markRead(n),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  String _prettyTime(DateTime dt) {
    final now = DateTime.now();
    final diff = now.difference(dt);
    if (diff.inMinutes < 1) return 'Just now';
    if (diff.inMinutes < 60) return '${diff.inMinutes}m ago';
    if (diff.inHours < 24) return '${diff.inHours}h ago';
    return '${dt.month}/${dt.day}/${dt.year}';
  }
}
