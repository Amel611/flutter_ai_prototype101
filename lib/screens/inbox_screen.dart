
import 'package:flutter/material.dart';
import '../services/messaging_service.dart';
import 'chat_screen.dart';

import '../widgets/rally_background.dart';
class InboxScreen extends StatefulWidget {
  const InboxScreen({super.key});

  @override
  State<InboxScreen> createState() => _InboxScreenState();
}

class _InboxScreenState extends State<InboxScreen>
    with SingleTickerProviderStateMixin {
  final MessagingService _messagingService = MessagingService();

  late final TabController _tabController;

  bool _isLoading = true;
  String? _error;

  List<Map<String, dynamic>> _conversations = [];
  List<Map<String, dynamic>> _messageRequests = [];
  List<Map<String, dynamic>> _groupInvitations = [];
  List<Map<String, dynamic>> _publicGroups = [];

  bool _isCreatingGroup = false;

  static const Color _primaryBlue = Color(0xFF8CB9D8);
  static const Color _darkBlue = Color(0xFF426B88);
  static const Color _lightBlue = Color(0xFFEAF4FA);
  static const Color _background = Color(0xFFF8FBFD);

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 3, vsync: this);
    _loadInbox();
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  // ---------------------------------------------------------
  // LOAD INBOX DATA
  // ---------------------------------------------------------

  Future<void> _loadInbox() async {
    if (!mounted) return;

    setState(() {
      _isLoading = true;
      _error = null;
    });

    try {
      final results = await Future.wait([
        _messagingService.fetchInbox(),
        _messagingService.fetchMessageRequests(),
        _messagingService.fetchGroupInvitations(),
        _messagingService.fetchPublicGroups(),
      ]);

      if (!mounted) return;

      setState(() {
        _conversations =
            List<Map<String, dynamic>>.from(results[0]);

        _messageRequests =
            List<Map<String, dynamic>>.from(results[1]);

        _groupInvitations =
            List<Map<String, dynamic>>.from(results[2]);

        _publicGroups =
            List<Map<String, dynamic>>.from(results[3]);

        _isLoading = false;
      });
    } catch (e) {
      if (!mounted) return;

      setState(() {
        _error = _friendlyError(e);
        _isLoading = false;
      });
    }
  }

  String _friendlyError(Object error) {
    final message = error.toString();

    if (message.contains('permission denied') ||
        message.contains('42501')) {
      return 'You do not have permission to access this information. '
          'Please check your Supabase policies.';
    }

    if (message.contains('SocketException') ||
        message.contains('Failed host lookup')) {
      return 'Unable to connect. Please check your internet connection.';
    }

    return 'Something went wrong while loading your inbox.\n$message';
  }

  // ---------------------------------------------------------
  // HELPERS
  // ---------------------------------------------------------

  List<Map<String, dynamic>> get _directConversations {
    return _conversations
        .where((item) => item['conversation_type'] == 'direct')
        .toList();
  }

  List<Map<String, dynamic>> get _groupConversations {
    return _conversations
        .where((item) => item['conversation_type'] == 'group')
        .toList();
  }

  String _displayName(Map<String, dynamic>? user) {
    if (user == null) return 'Unknown user';

    final displayName = user['display_name']?.toString().trim();
    final username = user['username']?.toString().trim();

    if (displayName != null && displayName.isNotEmpty) {
      return displayName;
    }

    if (username != null && username.isNotEmpty) {
      return '@$username';
    }

    return 'Unknown user';
  }

  String _username(Map<String, dynamic>? user) {
    final username = user?['username']?.toString();

    if (username == null || username.isEmpty) {
      return '';
    }

    return '@$username';
  }

  String _formatDate(dynamic value) {
    if (value == null) return '';

    final date = DateTime.tryParse(value.toString());

    if (date == null) return '';

    final now = DateTime.now();
    final difference = now.difference(date);

    if (difference.inMinutes < 1) return 'Now';
    if (difference.inHours < 1) {
      return '${difference.inMinutes}m';
    }
    if (difference.inDays < 1) {
      return '${difference.inHours}h';
    }
    if (difference.inDays == 1) return 'Yesterday';
    if (difference.inDays < 7) {
      return '${difference.inDays}d';
    }

    return '${date.day}/${date.month}/${date.year}';
  }

  void _showMessage(String message) {
    if (!mounted) return;

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  void _openConversation(Map<String, dynamic> conversation) {
  Navigator.push(
    context,
    MaterialPageRoute(
      builder: (context) => ChatScreen(
        conversation: conversation,
      ),
    ),
  ).then((_) {
    if (mounted) {
      _loadInbox();
    }
  });
}

  // ---------------------------------------------------------
  // MESSAGE REQUEST ACTIONS
  // ---------------------------------------------------------

  Future<void> _respondToMessageRequest(
    Map<String, dynamic> request,
    bool accept,
  ) async {
    try {
      await _messagingService.respondToMessageRequest(
        conversationId: request['id'].toString(),
        accept: accept,
      );

      _showMessage(
        accept
            ? 'Message request accepted.'
            : 'Message request declined.',
      );

      await _loadInbox();
    } catch (e) {
      _showMessage('Could not update request: $e');
    }
  }

  Future<void> _respondToGroupInvitation(
    Map<String, dynamic> invitation,
    bool accept,
  ) async {
    try {
      await _messagingService.respondToGroupInvitation(
        invitationId: invitation['id'].toString(),
        accept: accept,
      );

      _showMessage(
        accept
            ? 'You joined the group.'
            : 'Group invitation declined.',
      );

      await _loadInbox();
    } catch (e) {
      _showMessage('Could not update invitation: $e');
    }
  }

  // ---------------------------------------------------------
  // GROUP ACTIONS
  // ---------------------------------------------------------

  Future<void> _joinGroup(Map<String, dynamic> group) async {
    try {
      await _messagingService.joinPublicGroup(
        group['id'].toString(),
      );

      _showMessage('You joined ${group['name']}.');

      await _loadInbox();
    } catch (e) {
      _showMessage('Could not join group: $e');
    }
  }

  Future<void> _leaveGroup(Map<String, dynamic> group) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Leave group?'),
        content: Text(
          'Are you sure you want to leave "${group['name']}"?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text(
              'Leave',
              style: TextStyle(color: Colors.red),
            ),
          ),
        ],
      ),
    );

    if (confirmed != true) return;

    try {
      await _messagingService.leaveGroup(group['id'].toString());

      _showMessage('You left the group.');

      await _loadInbox();
    } catch (e) {
      _showMessage('Could not leave group: $e');
    }
  }

  Future<void> _showCreateGroupDialog() async {
    final nameController = TextEditingController();
    final descriptionController = TextEditingController();

    String visibility = 'public';

    final shouldCreate = await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        return StatefulBuilder(
          builder: (context, setDialogState) {
            return AlertDialog(
              title: const Text('Create a group'),
              content: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    TextField(
                      controller: nameController,
                      maxLength: 40,
                      decoration: const InputDecoration(
                        labelText: 'Group name',
                        hintText: 'e.g. Morning Runners',
                      ),
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: descriptionController,
                      maxLength: 150,
                      maxLines: 3,
                      decoration: const InputDecoration(
                        labelText: 'Description',
                        hintText: 'What is your group about?',
                      ),
                    ),
                    const SizedBox(height: 12),
                    DropdownButtonFormField<String>(
                      value: visibility,
                      decoration: const InputDecoration(
                        labelText: 'Group visibility',
                      ),
                      items: const [
                        DropdownMenuItem(
                          value: 'public',
                          child: Text('Public — anyone can join'),
                        ),
                        DropdownMenuItem(
                          value: 'private',
                          child: Text('Private — invitation only'),
                        ),
                      ],
                      onChanged: (value) {
                        if (value != null) {
                          setDialogState(() {
                            visibility = value;
                          });
                        }
                      },
                    ),
                  ],
                ),
              ),
              actions: [
                TextButton(
                  onPressed: () =>
                      Navigator.pop(dialogContext, false),
                  child: const Text('Cancel'),
                ),
                FilledButton(
                  onPressed: () {
                    if (nameController.text.trim().isEmpty) {
                      return;
                    }

                    Navigator.pop(dialogContext, true);
                  },
                  child: const Text('Create'),
                ),
              ],
            );
          },
        );
      },
    );

    if (shouldCreate == true) {
      setState(() {
        _isCreatingGroup = true;
      });

      try {
        await _messagingService.createGroup(
          name: nameController.text,
          description: descriptionController.text,
          visibility: visibility,
        );

        _showMessage('Your group has been created.');

        await _loadInbox();
      } catch (e) {
        _showMessage('Could not create group: $e');
      } finally {
        if (mounted) {
          setState(() {
            _isCreatingGroup = false;
          });
        }
      }
    }

    nameController.dispose();
    descriptionController.dispose();
  }

  // ---------------------------------------------------------
  // MAIN SCREEN
  // ---------------------------------------------------------

  @override
  Widget build(BuildContext context) {
    return RallyBackground(
      child: Scaffold(
      backgroundColor: Colors.transparent,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        foregroundColor: _darkBlue,
        elevation: 0,
        title: const Text(
          'Inbox',
          style: TextStyle(
            fontWeight: FontWeight.bold,
            color: _darkBlue,
          ),
        ),
        actions: [
          IconButton(
            tooltip: 'Refresh',
            onPressed: _isLoading ? null : _loadInbox,
            icon: const Icon(Icons.refresh_rounded),
          ),
        ],
        bottom: TabBar(
          controller: _tabController,
          labelColor: _darkBlue,
          unselectedLabelColor: Colors.grey,
          indicatorColor: _primaryBlue,
          indicatorWeight: 3,
          tabs: [
            const Tab(
              icon: Icon(Icons.chat_bubble_outline_rounded),
              text: 'Messages',
            ),
            Tab(
              icon: _tabIconWithCount(
                Icons.mark_email_unread_outlined,
                _messageRequests.length,
              ),
              text: 'Requests',
            ),
            const Tab(
              icon: Icon(Icons.groups_outlined),
              text: 'Groups',
            ),
          ],
        ),
      ),
      body: _buildBody(),
    ),
    );
  }

  Widget _buildBody() {
    if (_isLoading) {
      return const Center(
        child: CircularProgressIndicator(
          color: _primaryBlue,
        ),
      );
    }

    if (_error != null) {
      return _ErrorView(
        message: _error!,
        onRetry: _loadInbox,
      );
    }

    return TabBarView(
      controller: _tabController,
      children: [
        _buildMessagesTab(),
        _buildRequestsTab(),
        _buildGroupsTab(),
      ],
    );
  }

  Widget _tabIconWithCount(IconData icon, int count) {
    return Stack(
      clipBehavior: Clip.none,
      children: [
        Icon(icon),
        if (count > 0)
          Positioned(
            right: -9,
            top: -7,
            child: Container(
              padding: const EdgeInsets.all(3),
              decoration: const BoxDecoration(
                color: Colors.redAccent,
                shape: BoxShape.circle,
              ),
              constraints: const BoxConstraints(
                minWidth: 17,
                minHeight: 17,
              ),
              child: Text(
                count > 99 ? '99+' : '$count',
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontSize: 9,
                  color: Colors.white,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
          ),
      ],
    );
  }

  // ---------------------------------------------------------
  // MESSAGES TAB
  // ---------------------------------------------------------

  Widget _buildMessagesTab() {
    final conversations = _directConversations;

    if (conversations.isEmpty) {
      return _EmptyView(
        icon: Icons.chat_bubble_outline_rounded,
        title: 'No messages yet',
        subtitle:
            'Your accepted private conversations will appear here.',
        onRefresh: _loadInbox,
      );
    }

    return RefreshIndicator(
      color: _primaryBlue,
      onRefresh: _loadInbox,
      child: ListView.separated(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.symmetric(vertical: 12),
        itemCount: conversations.length,
        separatorBuilder: (_, __) => const Divider(
          height: 1,
          indent: 76,
          endIndent: 16,
        ),
        itemBuilder: (context, index) {
          final conversation = conversations[index];
          final user = conversation['other_user']
              as Map<String, dynamic>?;

          final lastMessage = conversation['last_message']
              as Map<String, dynamic>?;

          return _ConversationTile(
            title: _displayName(user),
            subtitle: lastMessage?['content']?.toString() ??
                'Start a conversation',
            username: _username(user),
            time: _formatDate(
              lastMessage?['created_at'] ??
                  conversation['last_message_at'],
            ),
            icon: Icons.person_outline_rounded,
            onTap: () => _openConversation(conversation),
          );
        },
      ),
    );
  }

  // ---------------------------------------------------------
  // REQUESTS TAB
  // ---------------------------------------------------------

  Widget _buildRequestsTab() {
    final incoming = _messageRequests
        .where((request) => request['is_incoming'] == true)
        .toList();

    final outgoing = _messageRequests
        .where((request) => request['is_incoming'] != true)
        .toList();

    if (_messageRequests.isEmpty) {
      return _EmptyView(
        icon: Icons.mark_email_unread_outlined,
        title: 'No message requests',
        subtitle:
            'New private message requests will appear here.',
        onRefresh: _loadInbox,
      );
    }

    return RefreshIndicator(
      color: _primaryBlue,
      onRefresh: _loadInbox,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.all(16),
        children: [
          if (incoming.isNotEmpty) ...[
            _sectionHeading('Incoming requests'),
            const SizedBox(height: 10),
            ...incoming.map(_buildIncomingRequestCard),
          ],
          if (outgoing.isNotEmpty) ...[
            const SizedBox(height: 20),
            _sectionHeading('Sent requests'),
            const SizedBox(height: 10),
            ...outgoing.map(_buildOutgoingRequestCard),
          ],
        ],
      ),
    );
  }

  Widget _buildIncomingRequestCard(
    Map<String, dynamic> request,
  ) {
    final user = request['other_user'] as Map<String, dynamic>?;
    final initialMessage = request['initial_message']
        as Map<String, dynamic>?;

    return Card(
      color: Colors.white,
      elevation: 0,
      margin: const EdgeInsets.only(bottom: 12),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: const BorderSide(color: Color(0xFFE5EEF4)),
      ),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                _Avatar(
                  name: _displayName(user),
                  color: _lightBlue,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        _displayName(user),
                        style: const TextStyle(
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      Text(
                        _username(user),
                        style: const TextStyle(
                          color: Colors.grey,
                          fontSize: 12,
                        ),
                      ),
                    ],
                  ),
                ),
                Text(
                  _formatDate(request['created_at']),
                  style: const TextStyle(
                    color: Colors.grey,
                    fontSize: 11,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: _background,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Text(
                initialMessage?['content']?.toString() ??
                    'No message content.',
                style: const TextStyle(fontSize: 13),
              ),
            ),
            const SizedBox(height: 14),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton(
                    onPressed: () =>
                        _respondToMessageRequest(request, false),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: Colors.redAccent,
                    ),
                    child: const Text('Decline'),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: FilledButton(
                    onPressed: () =>
                        _respondToMessageRequest(request, true),
                    style: FilledButton.styleFrom(
                      backgroundColor: _darkBlue,
                    ),
                    child: const Text('Accept'),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildOutgoingRequestCard(
    Map<String, dynamic> request,
  ) {
    final user = request['other_user'] as Map<String, dynamic>?;

    return Card(
      color: Colors.white,
      elevation: 0,
      margin: const EdgeInsets.only(bottom: 10),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: const BorderSide(color: Color(0xFFE5EEF4)),
      ),
      child: ListTile(
        leading: _Avatar(
          name: _displayName(user),
          color: _lightBlue,
        ),
        title: Text(
          _displayName(user),
          style: const TextStyle(fontWeight: FontWeight.w600),
        ),
        subtitle: Text(
          '${_username(user)} • Waiting for response',
          style: const TextStyle(fontSize: 12),
        ),
        trailing: const Icon(
          Icons.hourglass_top_rounded,
          color: _primaryBlue,
        ),
      ),
    );
  }

  // ---------------------------------------------------------
  // GROUPS TAB
  // ---------------------------------------------------------

  Widget _buildGroupsTab() {
    final myGroups = _groupConversations;

    return RefreshIndicator(
      color: _primaryBlue,
      onRefresh: _loadInbox,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.all(16),
        children: [
          SizedBox(
            width: double.infinity,
            child: FilledButton.icon(
              onPressed:
                  _isCreatingGroup ? null : _showCreateGroupDialog,
              icon: const Icon(Icons.add_rounded),
              label: Text(
                _isCreatingGroup ? 'Creating...' : 'Create a group',
              ),
              style: FilledButton.styleFrom(
                backgroundColor: _darkBlue,
                padding: const EdgeInsets.symmetric(vertical: 13),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
            ),
          ),

          if (_groupInvitations.isNotEmpty) ...[
            const SizedBox(height: 22),
            _sectionHeading('Group invitations'),
            const SizedBox(height: 10),
            ..._groupInvitations.map(_buildGroupInvitationCard),
          ],

          const SizedBox(height: 22),
          _sectionHeading('Your groups'),
          const SizedBox(height: 10),

          if (myGroups.isEmpty)
            _InlineEmpty(
              icon: Icons.groups_outlined,
              text: 'You have not joined any groups yet.',
            )
          else
            ...myGroups.map(_buildMyGroupCard),

          const SizedBox(height: 22),
          _sectionHeading('Discover public groups'),
          const SizedBox(height: 10),

          if (_publicGroups.isEmpty)
            _InlineEmpty(
              icon: Icons.explore_outlined,
              text: 'No public groups are available right now.',
            )
          else
            ..._publicGroups.map(_buildPublicGroupCard),
        ],
      ),
    );
  }

  Widget _buildMyGroupCard(Map<String, dynamic> group) {
    final memberCount = group['member_count'] ?? 0;

    return Card(
      color: Colors.white,
      elevation: 0,
      margin: const EdgeInsets.only(bottom: 10),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: const BorderSide(color: Color(0xFFE5EEF4)),
      ),
      child: ListTile(
        onTap: () => _openConversation(group),
        leading: const _GroupAvatar(),
        title: Text(
          group['name']?.toString() ?? 'Unnamed group',
          style: const TextStyle(fontWeight: FontWeight.w600),
        ),
        subtitle: Text(
          '$memberCount members • ${group['visibility']}',
          style: const TextStyle(fontSize: 12),
        ),
        trailing: PopupMenuButton<String>(
          onSelected: (value) {
            if (value == 'leave') {
              _leaveGroup(group);
            }
          },
          itemBuilder: (_) => const [
            PopupMenuItem(
              value: 'leave',
              child: Text('Leave group'),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildPublicGroupCard(Map<String, dynamic> group) {
    final alreadyJoined = _groupConversations.any(
      (item) => item['id'] == group['id'],
    );

    return Card(
      color: Colors.white,
      elevation: 0,
      margin: const EdgeInsets.only(bottom: 10),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: const BorderSide(color: Color(0xFFE5EEF4)),
      ),
      child: ListTile(
        leading: const _GroupAvatar(),
        title: Text(
          group['name']?.toString() ?? 'Unnamed group',
          style: const TextStyle(fontWeight: FontWeight.w600),
        ),
        subtitle: Text(
          group['description']?.toString().isNotEmpty == true
              ? group['description'].toString()
              : 'Public wellness group',
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(fontSize: 12),
        ),
        trailing: alreadyJoined
            ? const Icon(
                Icons.check_circle,
                color: Colors.green,
              )
            : TextButton(
                onPressed: () => _joinGroup(group),
                child: const Text('Join'),
              ),
      ),
    );
  }

  Widget _buildGroupInvitationCard(
    Map<String, dynamic> invitation,
  ) {
    final group = invitation['group'] as Map<String, dynamic>?;
    final groupName = group?['name']?.toString() ?? 'A group';

    return Card(
      color: Colors.white,
      elevation: 0,
      margin: const EdgeInsets.only(bottom: 10),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: const BorderSide(color: Color(0xFFE5EEF4)),
      ),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const _GroupAvatar(),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    groupName,
                    style: const TextStyle(
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton(
                    onPressed: () =>
                        _respondToGroupInvitation(invitation, false),
                    child: const Text('Decline'),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: FilledButton(
                    onPressed: () =>
                        _respondToGroupInvitation(invitation, true),
                    style: FilledButton.styleFrom(
                      backgroundColor: _darkBlue,
                    ),
                    child: const Text('Accept'),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  // ---------------------------------------------------------
  // SHARED WIDGETS
  // ---------------------------------------------------------

  Widget _sectionHeading(String title) {
    return Text(
      title,
      style: const TextStyle(
        fontSize: 16,
        fontWeight: FontWeight.bold,
        color: _darkBlue,
      ),
    );
  }
}

// ---------------------------------------------------------
// CONVERSATION TILE
// ---------------------------------------------------------

class _ConversationTile extends StatelessWidget {
  final String title;
  final String subtitle;
  final String username;
  final String time;
  final IconData icon;
  final VoidCallback onTap;

  const _ConversationTile({
    required this.title,
    required this.subtitle,
    required this.username,
    required this.time,
    required this.icon,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return ListTile(
      onTap: onTap,
      contentPadding: const EdgeInsets.symmetric(
        horizontal: 16,
        vertical: 5,
      ),
      leading: CircleAvatar(
        radius: 25,
        backgroundColor: const Color(0xFFEAF4FA),
        child: Icon(
          icon,
          color: const Color(0xFF426B88),
        ),
      ),
      title: Text(
        title,
        style: const TextStyle(fontWeight: FontWeight.w600),
      ),
      subtitle: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (username.isNotEmpty)
            Text(
              username,
              style: const TextStyle(
                fontSize: 11,
                color: Colors.grey,
              ),
            ),
          Text(
            subtitle,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ],
      ),
      trailing: Text(
        time,
        style: const TextStyle(
          fontSize: 11,
          color: Colors.grey,
        ),
      ),
    );
  }
}

// ---------------------------------------------------------
// AVATAR
// ---------------------------------------------------------

class _Avatar extends StatelessWidget {
  final String name;
  final Color color;

  const _Avatar({
    required this.name,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return CircleAvatar(
      radius: 23,
      backgroundColor: color,
      child: Text(
        name.isNotEmpty ? name[0].toUpperCase() : '?',
        style: const TextStyle(
          color: Color(0xFF426B88),
          fontWeight: FontWeight.bold,
        ),
      ),
    );
  }
}

class _GroupAvatar extends StatelessWidget {
  const _GroupAvatar();

  @override
  Widget build(BuildContext context) {
    return const CircleAvatar(
      radius: 23,
      backgroundColor: Color(0xFFEAF4FA),
      child: Icon(
        Icons.groups_rounded,
        color: Color(0xFF426B88),
      ),
    );
  }
}

// ---------------------------------------------------------
// EMPTY STATES
// ---------------------------------------------------------

class _EmptyView extends StatelessWidget {
  final IconData icon;
  final String title;
  final String subtitle;
  final Future<void> Function() onRefresh;

  const _EmptyView({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onRefresh,
  });

  @override
  Widget build(BuildContext context) {
    return RefreshIndicator(
      onRefresh: onRefresh,
      color: const Color(0xFF8CB9D8),
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        children: [
          SizedBox(
            height: MediaQuery.of(context).size.height * 0.55,
            child: Center(
              child: Padding(
                padding: const EdgeInsets.all(30),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(
                      icon,
                      size: 58,
                      color: const Color(0xFFAAC8DC),
                    ),
                    const SizedBox(height: 18),
                    Text(
                      title,
                      style: const TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                        color: Color(0xFF426B88),
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      subtitle,
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        color: Colors.grey,
                        height: 1.5,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _InlineEmpty extends StatelessWidget {
  final IconData icon;
  final String text;

  const _InlineEmpty({
    required this.icon,
    required this.text,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: const Color(0xFFE5EEF4)),
      ),
      child: Column(
        children: [
          Icon(icon, size: 30, color: const Color(0xFFAAC8DC)),
          const SizedBox(height: 8),
          Text(
            text,
            textAlign: TextAlign.center,
            style: const TextStyle(color: Colors.grey),
          ),
        ],
      ),
    );
  }
}

// ---------------------------------------------------------
// ERROR STATE
// ---------------------------------------------------------

class _ErrorView extends StatelessWidget {
  final String message;
  final VoidCallback onRetry;

  const _ErrorView({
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
              size: 52,
              color: Colors.grey,
            ),
            const SizedBox(height: 16),
            const Text(
              'Unable to load Inbox',
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              message,
              textAlign: TextAlign.center,
              style: const TextStyle(color: Colors.grey),
            ),
            const SizedBox(height: 18),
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
