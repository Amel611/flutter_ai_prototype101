
import 'package:flutter/material.dart';
import 'package:share_plus/share_plus.dart';
import '../services/social_feed_service.dart';
import '../services/public_profile_service.dart';
import 'create_post_screen.dart';
import 'post_comments_screen.dart';
import 'inbox_screen.dart';
import 'public_profile_screen.dart';

import '../widgets/rally_background.dart';
class SocialFeedScreen extends StatefulWidget {
  const SocialFeedScreen({super.key});

  @override
  State<SocialFeedScreen> createState() => _SocialFeedScreenState();
}

class _SocialFeedScreenState extends State<SocialFeedScreen> {
  final SocialFeedService _feedService = SocialFeedService();
  final PublicProfileService _profileService = PublicProfileService();

  int _selectedTab = 0;
  bool _isLoading = true;
  String? _error;
  List<Map<String, dynamic>> _posts = [];

  final Set<String> _joiningPostIds = {};
  final TextEditingController _searchController =
      TextEditingController();

  String _searchQuery = '';
  String _searchFilter = 'All';

  List<Map<String, dynamic>> _userSearchResults = [];
  bool _isSearchingUsers = false;
  String? _userSearchError;
  int _userSearchRequestId = 0;

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  void initState() {
    super.initState();
    _loadPosts();
  }

  Future<void> _loadPosts() async {
    setState(() {
      _isLoading = true;
      _error = null;
    });

    try {
      final posts = await _feedService.fetchPosts();

      if (!mounted) return;

      setState(() {
        _posts = posts;
        _isLoading = false;
      });
    } catch (e) {
      if (!mounted) return;

      setState(() {
        _error = e.toString();
        _isLoading = false;
      });
    }
  }

  // ==========================================
  // SEARCH REGISTERED USERS
  // ==========================================

  Future<void> _searchUsers(String query) async {
    final trimmedQuery = query.trim();
    final requestId = ++_userSearchRequestId;

    if (trimmedQuery.isEmpty) {
      if (!mounted) return;

      setState(() {
        _userSearchResults = [];
        _isSearchingUsers = false;
        _userSearchError = null;
      });
      return;
    }

    setState(() {
      _isSearchingUsers = true;
      _userSearchError = null;
    });

    try {
      final users = await _profileService.searchUsers(trimmedQuery);

      if (!mounted || requestId != _userSearchRequestId) return;

      setState(() {
        _userSearchResults = users;
        _isSearchingUsers = false;
        _userSearchError = null;
      });
    } catch (e) {
      if (!mounted || requestId != _userSearchRequestId) return;

      setState(() {
        _userSearchResults = [];
        _isSearchingUsers = false;
        _userSearchError = e.toString();
      });
    }
  }

  // ==========================================
  // OPEN INBOX
  // ==========================================

  void _openInbox() {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => const InboxScreen(),
      ),
    );
  }

  // ==========================================
  // OPEN PUBLIC PROFILE
  // ==========================================

  void _openPublicProfile(String? userId) {
    if (userId == null || userId.isEmpty) return;

    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => PublicProfileScreen(userId: userId),
      ),
    );
  }

  // ==========================================
  // CREATE POST
  // ==========================================

  Future<void> _openCreatePost() async {
    final result = await Navigator.push<bool>(
      context,
      MaterialPageRoute(
        builder: (_) => const CreatePostScreen(),
      ),
    );

    if (result == true && mounted) {
      await _loadPosts();
    }
  }

  // ==========================================
  // SHARE POST
  // ==========================================

  Future<void> _sharePost(Map<String, dynamic> post) async {
    final author = post['author'];

    final displayName =
        author?['display_name'] ?? 'Community member';
    final username = author?['username'] ?? 'user';
    final content = post['content'] ?? '';
    final isPlan = post['post_type'] == 'plan';

    final postType = isPlan ? 'Activity Plan' : 'Thought';

    final shareText = '''
$postType shared from the Wellness Community

$displayName (@$username)

$content

Shared from our Wellness Community app.
''';

    try {
      await SharePlus.instance.share(
        ShareParams(
          text: shareText,
          title: 'Share Community Post',
        ),
      );
    } catch (e) {
      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Could not share post: $e'),
        ),
      );
    }
  }

  // ==========================================
  // JOIN / LEAVE ACTIVITY
  // ==========================================

  Future<void> _toggleJoinActivity(
    Map<String, dynamic> post,
  ) async {
    final postId = post['id'].toString();
    final isJoined = post['joined_by_me'] == true;

    if (_joiningPostIds.contains(postId)) return;

    setState(() {
      _joiningPostIds.add(postId);
    });

    try {
      if (isJoined) {
        await _feedService.leaveActivity(postId);

        if (!mounted) return;

        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('You left the activity plan.'),
          ),
        );
      } else {
        final participantLimit = post['participant_limit'];
        final participantCount = post['participant_count'] ?? 0;

        if (participantLimit != null &&
            participantCount >= participantLimit) {
          if (!mounted) return;

          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('This activity plan is full.'),
            ),
          );

          return;
        }

        final success =
            await _feedService.joinActivity(postId);

        if (!mounted) return;

        if (!success) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text(
                'Could not join this activity plan.',
              ),
            ),
          );
          return;
        }

        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'You joined the activity plan!',
            ),
          ),
        );
      }

      await _loadPosts();
    } catch (e) {
      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Activity action failed: $e'),
        ),
      );
    } finally {
      if (mounted) {
        setState(() {
          _joiningPostIds.remove(postId);
        });
      }
    }
  }

  // ==========================================
  // MAIN BUILD
  // ==========================================

  @override
  Widget build(BuildContext context) {
    return RallyBackground(
      child: Scaffold(
      backgroundColor: Colors.transparent,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        title: const Text('Community', style: TextStyle(color: Colors.white)),
        centerTitle: false,
        actions: [
          IconButton(
            onPressed: _openInbox,
            icon: const Icon(Icons.mail_outline, color: Colors.white),
            tooltip: 'Inbox',
          ),
          IconButton(
            onPressed: _openCreatePost,
            icon: const Icon(Icons.add_circle_outline, color: Colors.white),
            tooltip: 'Create post',
          ),
        ],
      ),
      body: Column(
        children: [
          // SEARCH BAR
          Padding(
            padding: const EdgeInsets.symmetric(
              horizontal: 16,
            ),
            child: TextField(
              controller: _searchController,
              onChanged: (value) {
                final query = value.trim();

                setState(() {
                  _searchQuery = query.toLowerCase();
                });

                if (_searchFilter == 'Users') {
                  _searchUsers(query);
                }
              },
              decoration: InputDecoration(
                hintText:
                    'Search activities, thoughts, or users...',
                hintStyle: const TextStyle(color: Colors.white),
                prefixIcon: const Icon(Icons.search ,color: Colors.white),
                suffixIcon: _searchQuery.isNotEmpty
                    ? IconButton(
                        icon: const Icon(Icons.clear),
                        onPressed: () {
                          _searchController.clear();

                          setState(() {
                            _searchQuery = '';
                            _userSearchResults = [];
                            _userSearchError = null;
                          });

                          _userSearchRequestId++;
                        },
                      )
                    : null,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
                contentPadding:
                    const EdgeInsets.symmetric(vertical: 12),
              ),
            ),
          ),

          const SizedBox(height: 12),

          // SEARCH FILTERS
          Padding(
            padding: const EdgeInsets.symmetric(
              horizontal: 16,
            ),
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: [
                  'All',
                  'Activities',
                  'Thoughts',
                  'Users',
                ].map((filter) {
                  final isSelected =
                      _searchFilter == filter;

                  return Padding(
                    padding:
                        const EdgeInsets.only(right: 8),
                    child: ChoiceChip(
                      label: Text(filter),
                      selected: isSelected,
                      onSelected: (_) {
                        setState(() {
                          _searchFilter = filter;
                        });

                        if (filter == 'Users') {
                          _searchUsers(_searchController.text);
                        } else {
                          _userSearchRequestId++;

                          setState(() {
                            _isSearchingUsers = false;
                          });
                        }
                      },
                    ),
                  );
                }).toList(),
              ),
            ),
          ),

          const SizedBox(height: 12),

          // FEED / SAVED TABS
          Padding(
            padding: const EdgeInsets.symmetric(
              horizontal: 16,
            ),
            child: Row(
              children: [
                _buildTab('Feed', 0),
                const SizedBox(width: 12),
                _buildTab('Saved', 1),
              ],
            ),
          ),

          const SizedBox(height: 16),

          Expanded(
            child: _selectedTab == 0
                ? _buildFeed()
                : _buildSaved(),
          ),
        ],
      ),
    ),
    );
  }

  // ==========================================
  // TAB BUILDER
  // ==========================================

  Widget _buildTab(String title, int index) {
    final isSelected = _selectedTab == index;

    return Expanded(
      child: GestureDetector(
        onTap: () {
          setState(() {
            _selectedTab = index;
          });
        },
        child: Container(
          padding: const EdgeInsets.symmetric(
            vertical: 12,
          ),
          decoration: BoxDecoration(
            color: isSelected
                ? Theme.of(context).colorScheme.primary
                : const Color.fromARGB(255, 255, 255, 255),
            borderRadius: BorderRadius.circular(12),
          ),
          child: Text(
            title,
            textAlign: TextAlign.center,
            style: TextStyle(
              color: isSelected
                  ? Colors.white
                  : Theme.of(context).colorScheme.onSurface,
              fontWeight: FontWeight.bold,
            ),
          ),
        ),
      ),
    );
  }

  // ==========================================
  // FEED TAB
  // ==========================================

  Widget _buildFeed() {
    if (_searchFilter == 'Users') {
      return _buildUserSearchResults();
    }

    return _buildPostsList(savedOnly: false);
  }

  // ==========================================
  // USER SEARCH RESULTS
  // ==========================================

  Widget _buildUserSearchResults() {
    if (_searchQuery.isEmpty) {
      return const Center(
        child: Text(
          'Search by a person’s name or username.',
        ),
      );
    }

    if (_isSearchingUsers) {
      return const Center(
        child: CircularProgressIndicator(),
      );
    }

    if (_userSearchError != null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Text(
            'Could not search users.\n$_userSearchError',
            textAlign: TextAlign.center,
          ),
        ),
      );
    }

    if (_userSearchResults.isEmpty) {
      return const Center(
        child: Text(
          'No users found. Try another name or username.',
        ),
      );
    }

    return ListView.separated(
      padding: const EdgeInsets.symmetric(
        horizontal: 16,
        vertical: 8,
      ),
      itemCount: _userSearchResults.length,
      separatorBuilder: (_, __) => const Divider(height: 1),
      itemBuilder: (context, index) {
        final user = _userSearchResults[index];

        final userId = user['user_id']?.toString();
        final displayName =
            user['display_name']?.toString().trim();
        final username =
            user['username']?.toString().trim() ?? '';

        final title = displayName == null || displayName.isEmpty
            ? (username.isEmpty ? 'Wellness member' : username)
            : displayName;

        return ListTile(
          leading: const CircleAvatar(
            child: Icon(Icons.person_outline),
          ),
          title: Text(title),
          subtitle: username.isEmpty ? null : Text('@$username'),
          trailing: const Icon(Icons.chevron_right),
          onTap: () => _openPublicProfile(userId),
        );
      },
    );
  }

  // ==========================================
  // SAVED TAB
  // ==========================================

  Widget _buildSaved() {
    return _buildPostsList(savedOnly: true);
  }

  // ==========================================
  // SEARCH MATCHING
  // ==========================================

  bool _matchesSearch(Map<String, dynamic> post) {
    final query = _searchQuery;
    final author = post['author'];

    final displayName =
        (author?['display_name'] ?? '')
            .toString()
            .toLowerCase();

    final username =
        (author?['username'] ?? '')
            .toString()
            .toLowerCase();

    final content =
        (post['content'] ?? '')
            .toString()
            .toLowerCase();

    final isPlan = post['post_type'] == 'plan';

    final activityTitle =
        (post['activity_title'] ?? '')
            .toString()
            .toLowerCase();

    final activityType =
        (post['activity_type'] ?? '')
            .toString()
            .toLowerCase();

    final location =
        (post['location'] ?? '')
            .toString()
            .toLowerCase();

    final matchesText = query.isEmpty ||
        content.contains(query) ||
        displayName.contains(query) ||
        username.contains(query) ||
        activityTitle.contains(query) ||
        activityType.contains(query) ||
        location.contains(query);

    final matchesFilter = switch (_searchFilter) {
      'Activities' => isPlan,
      'Thoughts' => !isPlan,
      'Users' =>
        displayName.contains(query) ||
            username.contains(query),
      _ => true,
    };

    return matchesText && matchesFilter;
  }

  // ==========================================
  // POSTS LIST
  // ==========================================

  Widget _buildPostsList({
    required bool savedOnly,
  }) {
    if (_isLoading) {
      return const Center(
        child: CircularProgressIndicator(),
      );
    }

    if (_error != null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(
                Icons.error_outline,
                size: 48,
                color: Colors.red,
              ),

              const SizedBox(height: 12),

              Text(
                savedOnly
                    ? 'Could not load saved posts'
                    : 'Could not load the community feed',
              ),

              const SizedBox(height: 8),

              Text(
                _error!,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontSize: 12,
                  color: Colors.grey,
                ),
              ),

              const SizedBox(height: 16),

              FilledButton(
                onPressed: _loadPosts,
                child: const Text('Try again'),
              ),
            ],
          ),
        ),
      );
    }

    final displayedPosts = _posts.where((post) {
      final isSaved = post['saved_by_me'] == true;

      if (savedOnly && !isSaved) {
        return false;
      }

      return _matchesSearch(post);
    }).toList();

    if (displayedPosts.isEmpty) {
      return RefreshIndicator(
        onRefresh: _loadPosts,
        child: ListView(
          physics:
              const AlwaysScrollableScrollPhysics(),
          children: [
            const SizedBox(height: 180),

            Icon(
              savedOnly
                  ? Icons.bookmark_outline
                  : Icons.people_outline,
              size: 64,
              color: Colors.grey,
            ),

            const SizedBox(height: 16),

            Center(
              child: Text(
                savedOnly
                    ? 'Your saved posts'
                    : 'Your community feed is empty',
                style: const TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),

            const SizedBox(height: 8),

            Center(
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 24,
                ),
                child: Text(
                  savedOnly
                      ? 'Posts and activity plans you save will appear here.'
                      : 'Be the first to share a thought or activity plan!',
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    color: Colors.grey,
                  ),
                ),
              ),
            ),
          ],
        ),
      );
    }

    return RefreshIndicator(
      onRefresh: _loadPosts,
      child: ListView.builder(
        physics: const AlwaysScrollableScrollPhysics(),
        itemCount: displayedPosts.length,
        itemBuilder: (context, index) {
          final post = displayedPosts[index];
          return _buildPostCard(post);
        },
      ),
    );
  }

  // ==========================================
  // POST CARD
  // ==========================================

  Widget _buildPostCard(Map<String, dynamic> post) {
    final author = post['author'];

    final displayName =
        author?['display_name'] ?? 'Community member';

    final username =
        author?['username'] ?? 'user';

    final isLiked = post['liked_by_me'] == true;
    final isSaved = post['saved_by_me'] == true;
    final isPlan = post['post_type'] == 'plan';
    final isJoined = post['joined_by_me'] == true;

    final postId = post['id'].toString();

    final isJoinLoading =
        _joiningPostIds.contains(postId);

    final participantCount =
        post['participant_count'] ?? 0;

    final participantLimit =
        post['participant_limit'];

    final isFull = participantLimit != null &&
        participantCount >= participantLimit &&
        !isJoined;

    final authorId =
        author?['user_id']?.toString() ??
            post['user_id']?.toString();

    return Card(
      margin: const EdgeInsets.symmetric(
        horizontal: 16,
        vertical: 8,
      ),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // AUTHOR AND POST TYPE
            Row(
              children: [
                GestureDetector(
                  onTap: () => _openPublicProfile(authorId),
                  child: const CircleAvatar(
                    child: Icon(Icons.person_outline),
                  ),
                ),

                const SizedBox(width: 12),

                Expanded(
                  child: InkWell(
                    onTap: () => _openPublicProfile(authorId),
                    borderRadius: BorderRadius.circular(8),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 4),
                      child: Column(
                        crossAxisAlignment:
                            CrossAxisAlignment.start,
                        children: [
                          Text(
                            displayName,
                            style: const TextStyle(
                              fontWeight: FontWeight.bold,
                            ),
                          ),

                          Text(
                            '@$username',
                            style: const TextStyle(
                              color: Colors.grey,
                              fontSize: 12,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),

                Chip(
                  label: Text(
                    isPlan ? 'Activity Plan' : 'Thought',
                  ),
                ),
              ],
            ),

            const SizedBox(height: 12),

            // POST CONTENT
            Text(post['content'] ?? ''),

            // JOIN / LEAVE ACTIVITY PLAN
            if (isPlan) ...[
              const SizedBox(height: 12),

              Row(
                children: [
                  const Icon(
                    Icons.people_outline,
                    size: 18,
                  ),

                  const SizedBox(width: 6),

                  Text(
                    participantLimit != null
                        ? '$participantCount / $participantLimit participants'
                        : '$participantCount participants',
                    style: const TextStyle(
                      color: Colors.grey,
                      fontSize: 13,
                    ),
                  ),
                ],
              ),

              const SizedBox(height: 8),

              SizedBox(
                width: double.infinity,
                child: OutlinedButton.icon(
                  onPressed:
                      isJoinLoading || isFull
                          ? null
                          : () => _toggleJoinActivity(post),

                  icon: isJoinLoading
                      ? const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                          ),
                        )
                      : Icon(
                          isJoined
                              ? Icons.exit_to_app
                              : Icons.group_add_outlined,
                        ),

                  label: Text(
                    isJoinLoading
                        ? 'Please wait...'
                        : isJoined
                            ? 'Leave Activity'
                            : isFull
                                ? 'Plan Full'
                                : 'Join Activity',
                  ),

                  style: OutlinedButton.styleFrom(
                    foregroundColor: isJoined
                        ? Colors.red
                        : Theme.of(context)
                            .colorScheme.primary,
                  ),
                ),
              ),
            ],

            const SizedBox(height: 12),

            // POST ACTIONS
            Row(
              children: [
                // LIKE
                TextButton.icon(
                  onPressed: () async {
                    try {
                      await _feedService.toggleLike(
                        postId,
                        isLiked,
                      );

                      await _loadPosts();
                    } catch (e) {
                      if (!mounted) return;

                      ScaffoldMessenger.of(context)
                          .showSnackBar(
                        SnackBar(
                          content: Text(
                            'Could not update like: $e',
                          ),
                        ),
                      );
                    }
                  },

                  icon: Icon(
                    isLiked
                        ? Icons.favorite
                        : Icons.favorite_border,
                    color: isLiked ? Colors.red : null,
                  ),

                  label: Text(
                    '${post['like_count'] ?? 0}',
                  ),
                ),

                // COMMENTS
                TextButton.icon(
                  onPressed: () async {
                    await Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) => PostCommentsScreen(
                          postId: postId,
                        ),
                      ),
                    );

                    if (mounted) {
                      await _loadPosts();
                    }
                  },

                  icon: const Icon(
                    Icons.comment_outlined,
                  ),

                  label: const Text('Comments'),
                ),

                // SAVE / UNSAVE
                TextButton.icon(
                  onPressed: () async {
                    try {
                      await _feedService.toggleSave(
                        postId,
                        isSaved,
                      );

                      await _loadPosts();
                    } catch (e) {
                      if (!mounted) return;

                      ScaffoldMessenger.of(context)
                          .showSnackBar(
                        SnackBar(
                          content: Text(
                            'Could not save post: $e',
                          ),
                        ),
                      );
                    }
                  },

                  icon: Icon(
                    isSaved
                        ? Icons.bookmark
                        : Icons.bookmark_border,
                  ),

                  label: Text(
                    isSaved ? 'Saved' : 'Save',
                  ),
                ),

                // SHARE
                IconButton(
                  onPressed: () => _sharePost(post),
                  icon: const Icon(
                    Icons.share_outlined,
                  ),
                  tooltip: 'Share post',
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
