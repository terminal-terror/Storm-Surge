// Inbox-style list of chat threads.
// Opens ChatPage when you tap a thread.

import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'package:flutter_application_1/features/messages/models/conversation.dart';
import 'package:flutter_application_1/features/messages/data/message_service.dart';
import 'package:flutter_application_1/features/messages/pages/chat_page.dart';

class MessagesPage extends StatefulWidget {
  const MessagesPage({super.key});

  @override
  State<MessagesPage> createState() => _MessagesPageState();
}

class _MessagesPageState extends State<MessagesPage> {
  final _service = MessageService();

  Future<List<ChatThread>> _load() async {
    final me = Supabase.instance.client.auth.currentUser?.id;
    if (me == null) return [];
    return _service.listMyThreads(myUserId: me);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Messages')),
      body: FutureBuilder<List<ChatThread>>(
        future: _load(),
        builder: (context, snap) {
          if (snap.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }

          final threads = snap.data ?? const <ChatThread>[];
          if (threads.isEmpty) {
            return const Center(child: Text('No chats yet.'));
          }

          return ListView.separated(
            itemCount: threads.length,
            separatorBuilder: (_, _) => const Divider(height: 1),
            itemBuilder: (context, i) {
              final t = threads[i];

              final title = (t.requestTitle != null && t.requestTitle!.trim().isNotEmpty)
                  ? t.requestTitle!
                  : ((t.requestId != null && t.requestId!.isNotEmpty)
                      ? 'Request ${t.requestId!.substring(0, 8)}…'
                      : 'Thread ${t.id.substring(0, 8)}…');

              final subtitle = t.lastMessagePreview?.trim().isNotEmpty == true
                  ? t.lastMessagePreview!
                  : 'Tap to open chat';

              return ListTile(
                title: Text(title),
                subtitle: Text(
                  subtitle,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                trailing: t.lastMessageAt != null
                    ? Text(
                        _fmtTime(t.lastMessageAt!),
                        style: Theme.of(context).textTheme.labelSmall,
                      )
                    : null,
                onTap: () {
                  Navigator.of(context).push(
                    MaterialPageRoute(builder: (_) => ChatPage(thread: t)),
                  );
                },
              );
            },
          );
        },
      ),
    );
  }

  String _fmtTime(DateTime dt) {
    final h = dt.hour.toString().padLeft(2, '0');
    final m = dt.minute.toString().padLeft(2, '0');
    return '$h:$m';
  }
}
