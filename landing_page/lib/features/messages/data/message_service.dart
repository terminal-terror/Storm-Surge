// lib/features/messages/data/message_service.dart

import 'dart:typed_data';

import 'package:supabase_flutter/supabase_flutter.dart';

import 'package:flutter_application_1/features/messages/models/chat_message.dart';
import 'package:flutter_application_1/features/messages/models/conversation.dart';

class MessageService {
  final SupabaseClient _db;

  /// Prefix used to mark a chat message as an image message.
  ///
  /// We keep this inside the `message` text column so we don't require a DB
  /// migration to ship a working MVP.
  static const String imageMessagePrefix = '__IMAGE__:';

  /// Storage bucket used for chat image uploads.
  ///
  /// Make sure you create this bucket in Supabase Storage and set the access
  /// policy to match your app's needs.
  static const String chatImagesBucket = 'chat-images';

  MessageService({SupabaseClient? client})
      : _db = client ?? Supabase.instance.client;

  /// Lists threads for the current user (homeowner or contractor).
  /// Threads are stored in `public.chat_threads`.
  ///
  /// Also resolves request titles (best effort) so the UI can show the job title
  /// instead of "Chat Request ...".
  Future<List<ChatThread>> listMyThreads({required String myUserId}) async {
    final rows = await _db
        .from('chat_threads')
        .select('*')
        .or('homeowner_id.eq.$myUserId,contractor_id.eq.$myUserId')
        .order('created_at', ascending: false);

    // Resolve request titles in one batch (best effort).
    final requestIds = (rows as List)
        .map((r) => (r as Map<String, dynamic>)['request_id']?.toString())
        .where((id) => id != null && id.trim().isNotEmpty)
        .cast<String>()
        .toSet()
        .toList();

    final titleByRequestId = <String, String>{};
    if (requestIds.isNotEmpty) {
      try {
        final reqRows = await _db
            .from('repair_requests')
            .select('id,title')
            .inFilter('id', requestIds);

        for (final r in (reqRows as List)) {
          final m = Map<String, dynamic>.from(r);
          final id = m['id']?.toString();
          final title = m['title']?.toString();
          if (id != null && title != null && title.trim().isNotEmpty) {
            titleByRequestId[id] = title;
          }
        }
      } catch (_) {
        // If schema/RLS blocks this select, we still return threads (just no titles).
      }
    }

    final threads = <ChatThread>[];

    // For each thread, fetch the last message (simple + reliable; fine for small lists).
    for (final r in (rows as List)) {
      final row = r as Map<String, dynamic>;
      final threadId = row['id'].toString();
      final reqId = row['request_id']?.toString();

      final lastRows = await _db
          .from('chat_messages')
          .select('id,thread_id,sender_id,message,created_at')
          .eq('thread_id', threadId)
          .order('created_at', ascending: false)
          .limit(1);

      if ((lastRows as List).isNotEmpty) {
        final lm = Map<String, dynamic>.from(lastRows.first);
        final createdRaw = lm['created_at'];
        final lastAt =
            createdRaw == null ? null : DateTime.parse(createdRaw.toString());

        threads.add(ChatThread.fromRow(
          row,
          lastMessagePreview: lm['message']?.toString(),
          lastMessageAt: lastAt,
          lastMessageSenderId: lm['sender_id']?.toString(),
          requestTitle: (reqId != null) ? titleByRequestId[reqId] : null,
        ));
      } else {
        threads.add(ChatThread.fromRow(
          row,
          requestTitle: (reqId != null) ? titleByRequestId[reqId] : null,
        ));
      }
    }

    return threads;
  }

  /// Returns a realtime stream of messages for a thread.
  ///
  /// Supabase realtime streams don't support joins, so we resolve sender names
  /// in one extra query per update.
  Stream<List<ChatMessage>> streamThreadMessages({required String threadId}) {
    return _db
        .from('chat_messages')
        .stream(primaryKey: ['id'])
        .eq('thread_id', threadId)
        .order('created_at', ascending: true)
        .asyncMap((rows) async {
          // Resolve sender names
          final senderIds =
              rows.map((r) => r['sender_id'].toString()).toSet().toList();

          final profiles = senderIds.isEmpty
              ? <Map<String, dynamic>>[]
              : (await _db
                  .from('profiles')
                  .select('id,full_name')
                  .inFilter('id', senderIds)) as List;

          final nameById = <String, String>{
            for (final p in profiles)
              p['id'].toString(): (p['full_name']?.toString() ?? 'Unknown')
          };

          return rows.map((r) {
            final row = Map<String, dynamic>.from(r);
            row['sender_profile'] = {
              'full_name': nameById[row['sender_id'].toString()] ?? 'Unknown'
            };
            return ChatMessage.fromRow(row);
          }).toList();
        });
  }

  /// Loads messages once (non-stream).
  Future<List<ChatMessage>> loadThreadMessages({required String threadId}) async {
    final rows = await _db
        .from('chat_messages')
        .select('id,thread_id,sender_id,message,created_at')
        .eq('thread_id', threadId)
        .order('created_at', ascending: true);

    final list =
        (rows as List).map((r) => Map<String, dynamic>.from(r)).toList();

    final senderIds = list.map((r) => r['sender_id'].toString()).toSet().toList();

    final profiles = senderIds.isEmpty
        ? <Map<String, dynamic>>[]
        : (await _db
            .from('profiles')
            .select('id,full_name')
            .inFilter('id', senderIds)) as List;

    final nameById = <String, String>{
      for (final p in profiles)
        p['id'].toString(): (p['full_name']?.toString() ?? 'Unknown')
    };

    return list.map((r) {
      r['sender_profile'] = {'full_name': nameById[r['sender_id'].toString()] ?? 'Unknown'};
      return ChatMessage.fromRow(r);
    }).toList();
  }

  /// Sends a text message into `public.chat_messages`.
  Future<void> sendMessage({
    required String threadId,
    required String senderId,
    required String message,
  }) async {
    final payload = {
      'thread_id': threadId,
      'sender_id': senderId,
      'message': message,
      // created_at can be defaulted in DB; keeping client-side timestamp is ok too.
      'created_at': DateTime.now().toIso8601String(),
    };

    await _db.from('chat_messages').insert(payload);
  }

  /// Uploads a chat image to Supabase Storage and returns a public URL.
  ///
  /// Notes:
  /// - This uses `getPublicUrl` for simplicity (public bucket).
  /// - For private buckets, switch to signed URLs.
  /// - On Flutter Web, we must upload a Uint8List (hence the conversion).
  Future<String> uploadChatImage({
    required String threadId,
    required List<int> bytes,
    required String fileExt,
    String contentType = 'image/jpeg',
  }) async {
    final safeExt = fileExt.replaceAll('.', '').trim().toLowerCase();
    final id = DateTime.now().millisecondsSinceEpoch.toString();
    final path = 'threads/$threadId/$id.$safeExt';

    final Uint8List fileBytes = Uint8List.fromList(bytes);

    await _db.storage.from(chatImagesBucket).uploadBinary(
          path,
          fileBytes,
          fileOptions: FileOptions(contentType: contentType),
        );

    return _db.storage.from(chatImagesBucket).getPublicUrl(path);
  }

  /// Convenience helper: send an image message (stored in the message text).
  Future<void> sendImageMessage({
    required String threadId,
    required String senderId,
    required String imageUrl,
    String? caption,
  }) async {
    final cap = (caption ?? '').trim();
    final msg = cap.isEmpty
        ? '$imageMessagePrefix$imageUrl'
        : '$imageMessagePrefix$imageUrl\n$cap';

    await sendMessage(threadId: threadId, senderId: senderId, message: msg);
  }

  /// Creates a thread if one does not exist yet for the same request + participants.
  /// This helps avoid duplicates.
  Future<ChatThread> getOrCreateThread({
    required String requestId,
    required String homeownerId,
    required String contractorId,
  }) async {
    final existing = await _db
        .from('chat_threads')
        .select('*')
        .eq('request_id', requestId)
        .eq('homeowner_id', homeownerId)
        .eq('contractor_id', contractorId)
        .limit(1);

    if ((existing as List).isNotEmpty) {
      return ChatThread.fromRow(Map<String, dynamic>.from(existing.first));
    }

    final inserted = await _db
        .from('chat_threads')
        .insert({
          'request_id': requestId,
          'homeowner_id': homeownerId,
          'contractor_id': contractorId,
          'created_at': DateTime.now().toIso8601String(),
        })
        .select('*')
        .single();

    return ChatThread.fromRow(Map<String, dynamic>.from(inserted));
  }

  /// Helper used by the UI to detect image messages.
  static bool isImageMessage(String? message) {
    final m = (message ?? '').trim();
    return m.startsWith(imageMessagePrefix);
  }

  /// Helper used by the UI to extract the image URL from an image message.
  static String? extractImageUrl(String? message) {
    final m = (message ?? '').trim();
    if (!m.startsWith(imageMessagePrefix)) return null;
    final rest = m.substring(imageMessagePrefix.length).trim();
    if (rest.isEmpty) return null;
    // URL is the first line
    return rest.split('\n').first.trim();
  }

  /// Helper to extract caption text (everything after the first line)
  static String? extractImageCaption(String? message) {
    final m = (message ?? '').trim();
    if (!m.startsWith(imageMessagePrefix)) return null;
    final rest = m.substring(imageMessagePrefix.length).trim();
    final parts = rest.split('\n');
    if (parts.length <= 1) return null;
    final cap = parts.sublist(1).join('\n').trim();
    return cap.isEmpty ? null : cap;
  }
}
