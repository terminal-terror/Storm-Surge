// lib/features/messages/pages/chat_page.dart
//
// Chat UI for `chat_threads` + `chat_messages` schema.

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'package:flutter_application_1/features/messages/models/conversation.dart';
import 'package:flutter_application_1/features/messages/models/chat_message.dart';
import 'package:flutter_application_1/features/messages/data/message_service.dart';
import 'package:flutter_application_1/features/profile/pages/contractor_public_profile_page.dart';

class ChatPage extends StatefulWidget {
  final ChatThread thread;

  const ChatPage({super.key, required this.thread});

  @override
  State<ChatPage> createState() => _ChatPageState();
}

class _ChatPageState extends State<ChatPage> {
  final _msgCtrl = TextEditingController();
  final _scrollCtrl = ScrollController();
  final _picker = ImagePicker();

  late final MessageService _service;
  late final String _me;

  @override
  void initState() {
    super.initState();
    _service = MessageService();
    _me = Supabase.instance.client.auth.currentUser?.id ?? '';
  }

  @override
  void dispose() {
    _msgCtrl.dispose();
    _scrollCtrl.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    final text = _msgCtrl.text.trim();
    if (text.isEmpty || _me.isEmpty) return;

    _msgCtrl.clear();
    await _service.sendMessage(
      threadId: widget.thread.id,
      senderId: _me,
      message: text,
    );

    // Scroll to bottom after a beat.
    await Future.delayed(const Duration(milliseconds: 150));
    if (_scrollCtrl.hasClients) {
      _scrollCtrl.animateTo(
        _scrollCtrl.position.maxScrollExtent,
        duration: const Duration(milliseconds: 250),
        curve: Curves.easeOut,
      );
    }
  }

  Future<void> _pickAndSendImage() async {
    if (_me.isEmpty) return;

    try {
      final xfile = await _picker.pickImage(
        source: ImageSource.gallery,
        imageQuality: 85,
      );
      if (xfile == null) return;

      final bytes = await xfile.readAsBytes();
      final name = xfile.name;
      final dot = name.lastIndexOf('.');
      final ext = dot == -1 ? 'jpg' : name.substring(dot + 1);

      final contentType = _guessContentType(ext);
      final url = await _service.uploadChatImage(
        threadId: widget.thread.id,
        bytes: bytes,
        fileExt: ext,
        contentType: contentType,
      );

      await _service.sendImageMessage(
        threadId: widget.thread.id,
        senderId: _me,
        imageUrl: url,
      );

      await Future.delayed(const Duration(milliseconds: 150));
      if (_scrollCtrl.hasClients) {
        _scrollCtrl.animateTo(
          _scrollCtrl.position.maxScrollExtent,
          duration: const Duration(milliseconds: 250),
          curve: Curves.easeOut,
        );
      }
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Could not send image: $e')),
      );
    }
  }

  String _guessContentType(String ext) {
    final e = ext.toLowerCase().replaceAll('.', '').trim();
    switch (e) {
      case 'png':
        return 'image/png';
      case 'gif':
        return 'image/gif';
      case 'webp':
        return 'image/webp';
      case 'heic':
      case 'heif':
        return 'image/heic';
      case 'jpg':
      case 'jpeg':
      default:
        return 'image/jpeg';
    }
  }

  String _title() {
    final t = (widget.thread.requestTitle ?? '').trim();
    if (t.isNotEmpty) return t;

    // request_id is optional, so fall back to a short id.
    final rid = widget.thread.requestId;
    if (rid != null && rid.isNotEmpty) return 'Request ${rid.substring(0, 8)}…';
    return 'Chat ${widget.thread.id.substring(0, 8)}…';
  }

  bool get _canViewContractorProfile {
    final contractorId = widget.thread.contractorId;
    if (contractorId == null || contractorId.isEmpty) return false;

    // Only show for the homeowner viewing the thread.
    return widget.thread.homeownerId == _me;
  }

  void _openContractorProfile() {
    final contractorId = widget.thread.contractorId;
    if (contractorId == null || contractorId.isEmpty) return;
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => ContractorPublicProfilePage(contractorId: contractorId),
      ),
    );
  }

  bool _isImageMessage(ChatMessage m) {
    return m.message.startsWith(MessageService.imageMessagePrefix);
  }

  String _imageUrlFrom(ChatMessage m) {
    final raw = m.message.substring(MessageService.imageMessagePrefix.length);
    final firstLine = raw.split('\n').first.trim();
    return firstLine;
  }

  String _captionFrom(ChatMessage m) {
    final raw = m.message.substring(MessageService.imageMessagePrefix.length);
    final lines = raw.split('\n');
    if (lines.length <= 1) return '';
    return lines.sublist(1).join('\n').trim();
  }

  void _previewImage(String url) {
    showDialog(
      context: context,
      builder: (context) {
        return Dialog(
          child: InteractiveViewer(
            child: Image.network(url, fit: BoxFit.contain),
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(_title()),
        actions: [
          if (_canViewContractorProfile)
            IconButton(
              tooltip: 'View contractor profile',
              icon: const Icon(Icons.person),
              onPressed: _openContractorProfile,
            ),
        ],
      ),
      body: Column(
        children: [
          Expanded(
            child: StreamBuilder<List<ChatMessage>>(
              stream: _service.streamThreadMessages(threadId: widget.thread.id),
              builder: (context, snap) {
                if (snap.connectionState == ConnectionState.waiting && !snap.hasData) {
                  return const Center(child: CircularProgressIndicator());
                }

                final messages = snap.data ?? const <ChatMessage>[];
                if (messages.isEmpty) {
                  return const Center(
                    child: Text('No messages yet. Say hi 👋'),
                  );
                }

                return ListView.builder(
                  controller: _scrollCtrl,
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
                  itemCount: messages.length,
                  itemBuilder: (context, i) {
                    final m = messages[i];
                    final isMe = m.senderId == _me;
                    final isImg = _isImageMessage(m);
                    final caption = isImg ? _captionFrom(m) : '';

                    return Align(
                      alignment: isMe ? Alignment.centerRight : Alignment.centerLeft,
                      child: Container(
                        margin: const EdgeInsets.symmetric(vertical: 6),
                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                        constraints: const BoxConstraints(maxWidth: 420),
                        decoration: BoxDecoration(
                          color: isMe ? Colors.blue.withValues(alpha: 0.15) : Colors.grey.withValues(alpha: 0.15),
                          borderRadius: BorderRadius.circular(14),
                        ),
                        child: Column(
                          crossAxisAlignment:
                              isMe ? CrossAxisAlignment.end : CrossAxisAlignment.start,
                          children: [
                            Text(
                              isMe ? 'You' : m.senderName,
                              style: Theme.of(context).textTheme.labelSmall,
                            ),
                            const SizedBox(height: 4),
                            if (!isImg) Text(m.message),
                            if (isImg) ...[
                              GestureDetector(
                                onTap: () => _previewImage(_imageUrlFrom(m)),
                                child: ClipRRect(
                                  borderRadius: BorderRadius.circular(12),
                                  child: ConstrainedBox(
                                    constraints: const BoxConstraints(
                                      maxWidth: 280,
                                      maxHeight: 280,
                                    ),
                                    child: Image.network(
                                      _imageUrlFrom(m),
                                      fit: BoxFit.cover,
                                      loadingBuilder: (context, child, progress) {
                                        if (progress == null) return child;
                                        return const SizedBox(
                                          width: 280,
                                          height: 220,
                                          child: Center(child: CircularProgressIndicator()),
                                        );
                                      },
                                      // ignore: unnecessary_underscores
                                      errorBuilder: (context, _, __) {
                                        return const SizedBox(
                                          width: 280,
                                          height: 220,
                                          child: Center(child: Text('Image failed to load')),
                                        );
                                      },
                                    ),
                                  ),
                                ),
                              ),
                              if (caption.isNotEmpty) ...[
                                const SizedBox(height: 6),
                                Text(caption),
                              ]
                            ],
                          ],
                        ),
                      ),
                    );
                  },
                );
              },
            ),
          ),
          SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(12, 8, 12, 12),
              child: Row(
                children: [
                  IconButton(
                    tooltip: 'Send image',
                    onPressed: _pickAndSendImage,
                    icon: const Icon(Icons.photo),
                  ),
                  const SizedBox(width: 4),
                  Expanded(
                    child: TextField(
                      controller: _msgCtrl,
                      textInputAction: TextInputAction.send,
                      onSubmitted: (_) => _send(),
                      decoration: const InputDecoration(
                        hintText: 'Type a message…',
                        border: OutlineInputBorder(),
                        isDense: true,
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  ElevatedButton(
                    onPressed: _send,
                    child: const Text('Send'),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
