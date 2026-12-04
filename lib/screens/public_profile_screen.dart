import 'package:flutter/material.dart';
import '../services/public_profile_service.dart';
import '../services/messaging_service.dart';
import 'chat_screen.dart';
import 'inbox_screen.dart';

import '../widgets/rally_background.dart';
class PublicProfileScreen extends StatefulWidget {
  final String userId;

  const PublicProfileScreen({
    super.key,
    required this.userId,
  });

  @override
  State<PublicProfileScreen> createState() =>
      _PublicProfileScreenState();
}

class _PublicProfileScreenState extends State<PublicProfileScreen> {
  final PublicProfileService _profileService =
      PublicProfileService();

  final MessagingService _messagingService =
      MessagingService();

  Map<String, dynamic>? _profile;

  bool _isLoading = true;
  bool _isFollowing = false;
  bool _isActionLoading = false;
  bool _isMessageLoading = false;

  String? _error;

  bool get _isOwnProfile =>
      _profileService.currentUserId == widget.userId;

  @override
  void initState() {
    super.initState();
    _loadProfile();
  }

  // ---------------------------------------------------------
  // LOAD PROFILE
  // ---------------------------------------------------------

  Future<void> _loadProfile() async {
    if (!mounted) return;

    setState(() {
      _isLoading = true;
      _error = null;
    });

    try {
      final results = await Future.wait([
        _profileService.fetchProfile(widget.userId),
        _profileService.isFollowing(widget.userId),
      ]);

      if (!mounted) return;

      setState(() {
        _profile = results[0] as Map<String, dynamic>;
        _isFollowing = results[1] as bool;
        _isLoading = false;
      });
    } catch (e) {
      if (!mounted) return;

      setState(() {
        _error = e.toString().replaceFirst('Exception: ', '');
        _isLoading = false;
      });
    }
  }

  // ---------------------------------------------------------
  // AVATAR
  // ---------------------------------------------------------

  String _avatarPath(Map<String, dynamic> profile) {
    final type = profile['avatar_type']?.toString() ?? '';

    final xp =
        (profile['total_xp'] as num?)?.toInt() ?? 0;

    final stage =
        (profile['avatar_stage'] as num?)?.toInt() ?? 1;

    if (type.isEmpty) return '';

    if (xp <= 0) {
      final eggNames = {
        'dragon': 'Dragon_egg.jpg',
        'bunny': 'Bunny_egg.jpg',
        'penguin': 'Penguin_egg.jpg',
        'phoenix': 'Phoenix_egg.jpg',
      };

      final egg = eggNames[type];

      return egg == null
          ? ''
          : 'lib/assets/images/avatars/eggs/$egg';
    }

    if (!['dragon', 'bunny', 'penguin', 'phoenix']
        .contains(type)) {
      return '';
    }

    final imageStage = stage.clamp(1, 8);

    return 'lib/assets/images/avatars/$type/Stage$imageStage.png';
  }

  // ---------------------------------------------------------
  // FOLLOW / UNFOLLOW
  // ---------------------------------------------------------

  Future<void> _toggleFollow() async {
    if (_isActionLoading) return;

    setState(() {
      _isActionLoading = true;
    });

    try {
      if (_isFollowing) {
        await _profileService.unfollow(widget.userId);
      } else {
        await _profileService.follow(widget.userId);
      }

      if (!mounted) return;

      await _loadProfile();
    } catch (e) {
      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Could not update follow: $e'),
        ),
      );
    } finally {
      if (mounted) {
        setState(() {
          _isActionLoading = false;
        });
      }
    }
  }

  // ---------------------------------------------------------
  // MESSAGE BUTTON
  // ---------------------------------------------------------

  Future<void> _handleMessageTap() async {
    if (_isMessageLoading) return;

    if (_isOwnProfile) return;

    setState(() {
      _isMessageLoading = true;
    });

    try {
      // First check whether a conversation already exists.
      final existingConversation =
          await _messagingService.findDirectConversationWithUser(
        widget.userId,
      );

      if (!mounted) return;

      if (existingConversation != null) {
        final status =
            existingConversation['request_status']?.toString();

        if (status == 'accepted') {
          // Open the existing conversation rather than
          // creating another message request.
          Navigator.push(
            context,
            MaterialPageRoute(
              builder: (_) => ChatScreen(
                conversation: existingConversation,
              ),
            ),
          );

          return;
        }

        if (status == 'pending') {
          final currentUserId =
              _profileService.currentUserId;

          final requestedBy =
              existingConversation['requested_by']?.toString();

          final isOutgoing = requestedBy == currentUserId;

          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(
                isOutgoing
                    ? 'Your message request is still pending.'
                    : 'You already have a message request from this user. Check your Inbox.',
              ),
              action: SnackBarAction(
                label: 'Inbox',
                onPressed: () {
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) => const InboxScreen(),
                    ),
                  );
                },
              ),
            ),
          );

          return;
        }
      }

      // No accepted or pending conversation:
      // ask the user to send a new request.
      await _showMessageRequestDialog();
    } catch (e) {
      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Could not open conversation: $e'),
        ),
      );
    } finally {
      if (mounted) {
        setState(() {
          _isMessageLoading = false;
        });
      }
    }
  }

  // ---------------------------------------------------------
  // NEW MESSAGE REQUEST
  // ---------------------------------------------------------

  Future<void> _showMessageRequestDialog() async {
    // This dialog uses onChanged instead of a TextEditingController.
    // It avoids disposing a controller while the dialog route is
    // still completing its reverse transition animation.
    String draftMessage = '';

    final message = await showDialog<String>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Message request'),
        content: TextField(
          maxLines: 4,
          minLines: 2,
          onChanged: (value) => draftMessage = value,
          decoration: const InputDecoration(
            hintText: 'Write a short introduction...',
            border: OutlineInputBorder(),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () {
              final text = draftMessage.trim();

              if (text.isNotEmpty) {
                Navigator.pop(dialogContext, text);
              }
            },
            child: const Text('Send request'),
          ),
        ],
      ),
    );

    if (!mounted || message == null || message.trim().isEmpty) {
      return;
    }

    try {
      await _messagingService.createMessageRequest(
        recipientId: widget.userId,
        message: message.trim(),
      );

      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Message request sent successfully.'),
        ),
      );
    } catch (e) {
      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Could not send request: $e'),
        ),
      );
    }
  }

  // ---------------------------------------------------------
  // FOLLOWERS / FOLLOWING
  // ---------------------------------------------------------

  Future<void> _openConnections(bool followers) async {
    try {
      final users = await _profileService.fetchConnections(
        userId: widget.userId,
        followers: followers,
      );

      if (!mounted) return;

      showModalBottomSheet(
        context: context,
        isScrollControlled: true,
        builder: (sheetContext) => SafeArea(
          child: SizedBox(
            height:
                MediaQuery.of(sheetContext).size.height * 0.65,
            child: Column(
              children: [
                Padding(
                  padding: const EdgeInsets.all(16),
                  child: Text(
                    followers ? 'Followers' : 'Following',
                    style: const TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
                Expanded(
                  child: users.isEmpty
                      ? Center(
                          child: Text(
                            followers
                                ? 'No followers yet.'
                                : 'Not following anyone yet.',
                          ),
                        )
                      : ListView.builder(
                          itemCount: users.length,
                          itemBuilder: (context, index) {
                            final user = users[index];

                            final name =
                                user['display_name']
                                    ?.toString()
                                    .trim();

                            final username =
                                user['username']
                                    ?.toString()
                                    .trim();

                            final displayName =
                                (name == null || name.isEmpty)
                                    ? (username ?? 'User')
                                    : name;

                            return ListTile(
                              leading: const CircleAvatar(
                                child: Icon(Icons.person),
                              ),
                              title: Text(displayName),
                              subtitle: username == null ||
                                      username.isEmpty
                                  ? null
                                  : Text('@$username'),
                            );
                          },
                        ),
                ),
              ],
            ),
          ),
        ),
      );
    } catch (e) {
      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Could not load connections: $e'),
        ),
      );
    }
  }

    // ---------------------------------------------------------
  // FOLLOWERS / FOLLOWING
  // ---------------------------------------------------------

 

  // ---------------------------------------------------------
  // STAT BUTTON
  // ---------------------------------------------------------

  Widget _statButton(
    String label,
    dynamic value,
    VoidCallback onTap,
  ) {
    return Expanded(
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 10),
          child: Column(
            children: [
              Text(
                '${value ?? 0}',
                style: const TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 3),
              Text(
                label,
                style: TextStyle(
                  color: Colors.grey.shade600,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  // ---------------------------------------------------------
  // PROFILE CONTENT
  // ---------------------------------------------------------

  Widget _buildProfile(Map<String, dynamic> profile) {
    final displayName =
        profile['display_name']?.toString().trim().isNotEmpty ==
                true
            ? profile['display_name'].toString()
            : profile['username']?.toString() ??
                'Wellness member';

    final username =
        profile['username']?.toString() ?? 'user';

    final xp =
        (profile['total_xp'] as num?)?.toInt() ?? 0;

    final level =
        (profile['level'] as num?)?.toInt() ?? 1;

    final currentLevelXp = xp % 100;

    final badges = (profile['badges'] as List?) ?? [];

    final avatar = _avatarPath(profile);

    return RefreshIndicator(
      onRefresh: _loadProfile,
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          // PROFILE HEADER
          Card(
            elevation: 2,
            child: Padding(
              padding: const EdgeInsets.all(20),
              child: Column(
                children: [
                  if (avatar.isNotEmpty)
                    SizedBox(
                      height: 150,
                      child: Image.asset(
                        avatar,
                        fit: BoxFit.contain,
                        errorBuilder: (
                          context,
                          error,
                          stackTrace,
                        ) =>
                            const Icon(
                          Icons.person,
                          size: 90,
                          color: Colors.blueGrey,
                        ),
                      ),
                    )
                  else
                    const CircleAvatar(
                      radius: 48,
                      child: Icon(
                        Icons.person,
                        size: 48,
                      ),
                    ),

                  const SizedBox(height: 12),

                  Text(
                    displayName,
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      fontSize: 23,
                      fontWeight: FontWeight.bold,
                    ),
                  ),

                  Text(
                    '@$username',
                    style: TextStyle(
                      color: Colors.grey.shade600,
                    ),
                  ),

                  if (profile['avatar_type'] != null) ...[
                    const SizedBox(height: 6),
                    Text(
                      '${profile['avatar_type'].toString().toUpperCase()} COMPANION'
                      ' • ${xp <= 0 ? 'Egg' : 'Stage ${profile['avatar_stage'] ?? 1}'}',
                      style: TextStyle(
                        color:
                            Theme.of(context).colorScheme.primary,
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                        letterSpacing: 0.6,
                      ),
                    ),
                  ],

                  const SizedBox(height: 18),

                  Row(
                    children: [
                      _statButton(
                        'Followers',
                        profile['followers_count'],
                        () => _openConnections(true),
                      ),
                      _statButton(
                        'Following',
                        profile['following_count'],
                        () => _openConnections(false),
                      ),
                    ],
                  ),

                  if (!_isOwnProfile) ...[
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        Expanded(
                          child: FilledButton.icon(
                            onPressed: _isActionLoading
                                ? null
                                : _toggleFollow,
                            icon: _isActionLoading
                                ? const SizedBox(
                                    width: 16,
                                    height: 16,
                                    child:
                                        CircularProgressIndicator(
                                      strokeWidth: 2,
                                    ),
                                  )
                                : Icon(
                                    _isFollowing
                                        ? Icons
                                            .person_remove_alt_1
                                        : Icons
                                            .person_add_alt_1,
                                  ),
                            label: Text(
                              _isFollowing
                                  ? 'Following'
                                  : 'Follow',
                            ),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: OutlinedButton.icon(
                            onPressed: _isMessageLoading
                                ? null
                                : _handleMessageTap,
                            icon: _isMessageLoading
                                ? const SizedBox(
                                    width: 16,
                                    height: 16,
                                    child:
                                        CircularProgressIndicator(
                                      strokeWidth: 2,
                                    ),
                                  )
                                : const Icon(Icons.mail_outline),
                            label: const Text('Message'),
                          ),
                        ),
                      ],
                    ),
                  ],
                ],
              ),
            ),
          ),

          const SizedBox(height: 16),

          // FITNESS LEVEL
          Card(
            child: Padding(
              padding: const EdgeInsets.all(18),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Fitness level',
                    style: TextStyle(
                      fontWeight: FontWeight.bold,
                    ),
                  ),

                  const SizedBox(height: 10),

                  Row(
                    children: [
                      const Icon(
                        Icons.stars_rounded,
                        color: Colors.amber,
                        size: 30,
                      ),
                      const SizedBox(width: 10),
                      Text(
                        'Level $level',
                        style: const TextStyle(
                          fontSize: 21,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const Spacer(),
                      Text('$xp XP'),
                    ],
                  ),

                  const SizedBox(height: 12),

                  ClipRRect(
                    borderRadius: BorderRadius.circular(12),
                    child: LinearProgressIndicator(
                      value: currentLevelXp / 100,
                      minHeight: 9,
                    ),
                  ),

                  const SizedBox(height: 6),

                  Text(
                    '$currentLevelXp / 100 XP to the next level',
                    style: TextStyle(
                      fontSize: 12,
                      color: Colors.grey.shade600,
                    ),
                  ),
                ],
              ),
            ),
          ),

                    const SizedBox(height: 16),

          const Text(
            'Fitness activity',
            style: TextStyle(
              fontSize: 19,
              fontWeight: FontWeight.bold,
            ),
          ),

          const SizedBox(height: 8),

          GridView.count(
            crossAxisCount: 2,
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            childAspectRatio: 1.55,
            children: [
              _activityCard(
                'Workouts',
                profile['total_workouts'],
                Icons.fitness_center,
              ),
              _activityCard(
                'Workout minutes',
                profile['total_minutes'],
                Icons.timer_outlined,
              ),
              _activityCard(
                'Active days',
                profile['active_days'],
                Icons.calendar_today,
              ),
              _activityCard(
                'Badges earned',
                badges.length,
                Icons.emoji_events_outlined,
              ),
            ],
          ),

          const SizedBox(height: 16),

          const Text(
            'Earned badges',
            style: TextStyle(
              fontSize: 19,
              fontWeight: FontWeight.bold,
            ),
          ),

          const SizedBox(height: 8),

          if (badges.isEmpty)
            const Card(
              child: Padding(
                padding: EdgeInsets.all(18),
                child: Text('No badges earned yet.'),
              ),
            )
          else
            ...badges.map((item) {
              final badge =
                  Map<String, dynamic>.from(item as Map);

              return Card(
                child: ListTile(
                  leading: CircleAvatar(
                    backgroundColor: Theme.of(context)
                        .colorScheme
                        .primaryContainer,
                    child: Text(
                      badge['icon']?.toString() ?? '🏆',
                      style: const TextStyle(fontSize: 22),
                    ),
                  ),
                  title: Text(
                    badge['reward']?.toString() ??
                        'Achievement',
                    style: const TextStyle(
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  subtitle: Text(
                    badge['description']?.toString() ?? '',
                  ),
                ),
              );
            }),
        ],
      ),
    );
  }

  // ---------------------------------------------------------
  // ACTIVITY CARD
  // ---------------------------------------------------------

  Widget _activityCard(
    String title,
    dynamic value,
    IconData icon,
  ) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              icon,
              color: Theme.of(context).colorScheme.primary,
            ),
            const SizedBox(height: 8),
            Text(
              '${value ?? 0}',
              style: const TextStyle(
                fontSize: 21,
                fontWeight: FontWeight.bold,
              ),
            ),
            Text(
              title,
              style: TextStyle(
                fontSize: 12,
                color: Colors.grey.shade600,
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ---------------------------------------------------------
  // MAIN BUILD
  // ---------------------------------------------------------

  @override
  Widget build(BuildContext context) {
    return RallyBackground(
      child: Scaffold(
      backgroundColor: Colors.transparent,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        title: const Text('Profile'),
        centerTitle: true,
      ),
      body: _isLoading
          ? const Center(
              child: CircularProgressIndicator(),
            )
          : _error != null
              ? Center(
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(
                          Icons.error_outline,
                          size: 44,
                        ),
                        const SizedBox(height: 12),
                        Text(
                          _error!,
                          textAlign: TextAlign.center,
                        ),
                        const SizedBox(height: 12),
                        FilledButton(
                          onPressed: _loadProfile,
                          child: const Text('Try again'),
                        ),
                      ],
                    ),
                  ),
                )
              : _buildProfile(_profile!),
    ),
    );
  }
}