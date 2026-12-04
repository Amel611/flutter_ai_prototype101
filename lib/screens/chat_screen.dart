
import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../services/messaging_service.dart';

import '../widgets/rally_background.dart';
class ChatScreen extends StatefulWidget {
  final Map<String, dynamic> conversation;

  const ChatScreen({
    super.key,
    required this.conversation,
  });

  @override
  State<ChatScreen> createState() => _ChatScreenState();
}

class _ChatScreenState extends State<ChatScreen> {
  final MessagingService _messagingService = MessagingService();
  final TextEditingController _messageController =
      TextEditingController();
  final ScrollController _scrollController = ScrollController();

  List<Map<String, dynamic>> _messages = [];

  RealtimeChannel? _messageChannel;

  bool _isLoading = true;
  bool _isSending = false;
  String? _error;

  String get _currentUserId =>
      Supabase.instance.client.auth.currentUser?.id ?? '';

  bool get _isGroup =>
      widget.conversation['conversation_type'] == 'group';

  String get _chatTitle {
    if (_isGroup) {
      return widget.conversation['name']?.toString() ??
          'Group conversation';
    }

    final otherUser =
        widget.conversation['other_user'] as Map<String, dynamic>?;

    final displayName =
        otherUser?['display_name']?.toString().trim();

    if (displayName != null && displayName.isNotEmpty) {
      return displayName;
    }

    final username = otherUser?['username']?.toString();

    return username != null && username.isNotEmpty
        ? '@$username'
        : 'Conversation';
  }

  @override
  void initState() {
    super.initState();
    _loadMessages();
    _subscribeToMessages();
  }

  @override
  void dispose() {
    _messageController.dispose();
    _scrollController.dispose();

    final channel = _messageChannel;
    if (channel != null) {
      _messagingService.unsubscribe(channel);
    }

    super.dispose();
  }

  // ---------------------------------------------------------
  // LOAD MESSAGES
  // ---------------------------------------------------------

  Future<void> _loadMessages({bool showLoading = true}) async {
    if (!mounted) return;

    if (showLoading) {
      setState(() {
        _isLoading = true;
        _error = null;
      });
    }

    try {
      final messages = await _messagingService.fetchMessages(
        widget.conversation['id'].toString(),
      );

      if (!mounted) return;

      setState(() {
        _messages = messages;
        _isLoading = false;
        _error = null;
      });

      _scrollToBottom();
    } catch (e) {
      if (!mounted) return;

      setState(() {
        _isLoading = false;
        _error = e.toString();
      });
    }
  }

  // ---------------------------------------------------------
  // REALTIME
  // ---------------------------------------------------------

  void _subscribeToMessages() {
    _messageChannel = _messagingService.subscribeToMessages(
      conversationId: widget.conversation['id'].toString(),
      onChange: () {
        _loadMessages(showLoading: false);
      },
    );
  }

  void _scrollToBottom() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!_scrollController.hasClients) return;

      _scrollController.animateTo(
        _scrollController.position.maxScrollExtent,
        duration: const Duration(milliseconds: 250),
        curve: Curves.easeOut,
      );
    });
  }

  // ---------------------------------------------------------
  // SEND MESSAGE
  // ---------------------------------------------------------

  Future<void> _sendMessage() async {
    final content = _messageController.text.trim();

    if (content.isEmpty || _isSending) return;

    setState(() {
      _isSending = true;
    });

    _messageController.clear();

    try {
      await _messagingService.sendMessage(
        conversationId: widget.conversation['id'].toString(),
        content: content,
      );

      await _loadMessages(showLoading: false);
    } catch (e) {
      if (!mounted) return;

      _messageController.text = content;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Could not send message: $e'),
          behavior: SnackBarBehavior.floating,
        ),
      );
    } finally {
      if (mounted) {
        setState(() {
          _isSending = false;
        });
      }
    }
  }

  // ---------------------------------------------------------
  // FORMATTING
  // ---------------------------------------------------------

  String _formatTime(dynamic value) {
    if (value == null) return '';

    final date = DateTime.tryParse(value.toString());

    if (date == null) return '';

    final localDate = date.toLocal();

    final hour = localDate.hour % 12 == 0
        ? 12
        : localDate.hour % 12;

    final minute = localDate.minute.toString().padLeft(2, '0');
    final period = localDate.hour >= 12 ? 'PM' : 'AM';

    return '$hour:$minute $period';
  }

  String _formatDateHeader(DateTime date) {
    final now = DateTime.now();

    final today = DateTime(now.year, now.month, now.day);
    final messageDate =
        DateTime(date.year, date.month, date.day);

    if (messageDate == today) return 'Today';
    if (messageDate == today.subtract(const Duration(days: 1))) {
      return 'Yesterday';
    }

    return '${date.day}/${date.month}/${date.year}';
  }

  // ---------------------------------------------------------
  // MESSAGE LIST
  // ---------------------------------------------------------

  Widget _buildMessageList() {
    if (_messages.isEmpty) {
      return const Center(
        child: Padding(
          padding: EdgeInsets.all(30),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                Icons.waving_hand_rounded,
                size: 45,
                color: Color(0xFFAAC8DC),
              ),
              SizedBox(height: 14),
              Text(
                'Start the conversation',
                style: TextStyle(
                  fontSize: 17,
                  fontWeight: FontWeight.bold,
                  color: Color(0xFF426B88),
                ),
              ),
              SizedBox(height: 6),
              Text(
                'Send your first message below.',
                style: TextStyle(color: Colors.grey),
              ),
            ],
          ),
        ),
      );
    }

    return ListView.builder(
      controller: _scrollController,
      padding: const EdgeInsets.symmetric(
        horizontal: 14,
        vertical: 18,
      ),
      itemCount: _messages.length,
      itemBuilder: (context, index) {
        final message = _messages[index];

        final isMine = message['sender_id'] == _currentUserId;

        final messageDate =
            DateTime.tryParse(message['created_at']?.toString() ?? '');

        final previousDate = index > 0
            ? DateTime.tryParse(
                _messages[index - 1]['created_at']?.toString() ?? '',
              )
            : null;

        final showDate = messageDate != null &&
            (previousDate == null ||
                messageDate.year != previousDate.year ||
                messageDate.month != previousDate.month ||
                messageDate.day != previousDate.day);

        return Column(
          children: [
            if (showDate)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 14),
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 13,
                    vertical: 6,
                  ),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Text(
                    _formatDateHeader(messageDate),
                    style: const TextStyle(
                      color: Colors.grey,
                      fontSize: 11,
                    ),
                  ),
                ),
              ),
            _MessageBubble(
              content: message['content']?.toString() ?? '',
              time: _formatTime(message['created_at']),
              isMine: isMine,
            ),
          ],
        );
      },
    );
  }

  // ---------------------------------------------------------
  // BUILD
  // ---------------------------------------------------------

  @override
  Widget build(BuildContext context) {
    return RallyBackground(
      child: Scaffold(
      backgroundColor: Colors.transparent,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        foregroundColor: const Color(0xFF426B88),
        elevation: 0,
        titleSpacing: 0,
        title: Row(
          children: [
            CircleAvatar(
              radius: 19,
              backgroundColor: const Color(0xFFEAF4FA),
              child: Icon(
                _isGroup
                    ? Icons.groups_rounded
                    : Icons.person_outline_rounded,
                color: const Color(0xFF426B88),
                size: 21,
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    _chatTitle,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.bold,
                      color: Color(0xFF426B88),
                    ),
                  ),
                  Text(
                    _isGroup ? 'Group conversation' : 'Private conversation',
                    style: const TextStyle(
                      fontSize: 11,
                      color: Colors.grey,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
        actions: [
          IconButton(
            tooltip: 'Refresh messages',
            onPressed: () => _loadMessages(),
            icon: const Icon(Icons.refresh_rounded),
          ),
        ],
      ),
      body: SafeArea(
        child: Column(
          children: [
            Expanded(
              child: _isLoading
                  ? const Center(
                      child: CircularProgressIndicator(
                        color: Color(0xFF8CB9D8),
                      ),
                    )
                  : _error != null
                      ? _ChatErrorView(
                          message: _error!,
                          onRetry: () => _loadMessages(),
                        )
                      : _buildMessageList(),
            ),
            _buildMessageInput(),
          ],
        ),
      ),
    ),
    );
  }

  // ---------------------------------------------------------
  // MESSAGE INPUT
  // ---------------------------------------------------------

  Widget _buildMessageInput() {
    return Container(
      padding: const EdgeInsets.fromLTRB(12, 10, 12, 12),
      decoration: const BoxDecoration(
        color: Colors.white,
        border: Border(
          top: BorderSide(color: Color(0xFFE5EEF4)),
        ),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          Expanded(
            child: TextField(
              controller: _messageController,
              minLines: 1,
              maxLines: 5,
              textCapitalization: TextCapitalization.sentences,
              enabled: !_isSending,
              onSubmitted: (_) => _sendMessage(),
              decoration: InputDecoration(
                hintText: 'Write a message...',
                filled: true,
                fillColor: const Color(0xFFF4F8FB),
                contentPadding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 12,
                ),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(24),
                  borderSide: BorderSide.none,
                ),
              ),
            ),
          ),
          const SizedBox(width: 8),
          Material(
            color: const Color(0xFF426B88),
            shape: const CircleBorder(),
            child: IconButton(
              onPressed: _isSending ? null : _sendMessage,
              icon: _isSending
                  ? const SizedBox(
                      width: 19,
                      height: 19,
                      child: CircularProgressIndicator(
                        color: Colors.white,
                        strokeWidth: 2,
                      ),
                    )
                  : const Icon(
                      Icons.send_rounded,
                      color: Colors.white,
                    ),
            ),
          ),
        ],
      ),
    );
  }
}

// ---------------------------------------------------------
// MESSAGE BUBBLE
// ---------------------------------------------------------

class _MessageBubble extends StatelessWidget {
  final String content;
  final String time;
  final bool isMine;

  const _MessageBubble({
    required this.content,
    required this.time,
    required this.isMine,
  });

  @override
  Widget build(BuildContext context) {
    final bubbleColor = isMine
        ? const Color(0xFF426B88)
        : Colors.white;

    final textColor = isMine ? Colors.white : const Color(0xFF334B5D);

    return Align(
      alignment:
          isMine ? Alignment.centerRight : Alignment.centerLeft,
      child: Container(
        constraints: BoxConstraints(
          maxWidth: MediaQuery.of(context).size.width * 0.78,
        ),
        margin: const EdgeInsets.only(bottom: 10),
        padding: const EdgeInsets.symmetric(
          horizontal: 14,
          vertical: 10,
        ),
        decoration: BoxDecoration(
          color: bubbleColor,
          borderRadius: BorderRadius.only(
            topLeft: const Radius.circular(17),
            topRight: const Radius.circular(17),
            bottomLeft: Radius.circular(isMine ? 17 : 4),
            bottomRight: Radius.circular(isMine ? 4 : 17),
          ),
          border: isMine
              ? null
              : Border.all(color: const Color(0xFFE5EEF4)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            Text(
              content,
              style: TextStyle(
                color: textColor,
                fontSize: 14,
                height: 1.4,
              ),
            ),
            const SizedBox(height: 5),
            Text(
              time,
              style: TextStyle(
                color: isMine
                    ? Colors.white70
                    : Colors.grey,
                fontSize: 10,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ---------------------------------------------------------
// ERROR VIEW
// ---------------------------------------------------------

class _ChatErrorView extends StatelessWidget {
  final String message;
  final VoidCallback onRetry;

  const _ChatErrorView({
    required this.message,
    required this.onRetry,
  });

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(
              Icons.cloud_off_outlined,
              size: 45,
              color: Colors.grey,
            ),
            const SizedBox(height: 14),
            const Text(
              'Could not load messages',
              style: TextStyle(
                fontWeight: FontWeight.bold,
                fontSize: 17,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              message,
              textAlign: TextAlign.center,
              style: const TextStyle(color: Colors.grey),
            ),
            const SizedBox(height: 16),
            FilledButton.icon(
              onPressed: onRetry,
              icon: const Icon(Icons.refresh),
              label: const Text('Try again'),
            ),
          ],
        ),
      ),
    );
  }
}
