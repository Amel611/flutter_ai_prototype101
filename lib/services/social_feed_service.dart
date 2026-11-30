
import 'package:supabase_flutter/supabase_flutter.dart';

class SocialFeedService {
  final SupabaseClient _supabase = Supabase.instance.client;

  /// Fetch active community posts and their public author information.
  
  /// Fetch active community posts with public author and participation data.
  /// Fetch active posts with author, participation, likes, and saved status.
Future<List<Map<String, dynamic>>> fetchPosts() async {
  final posts = await _supabase
      .from('posts')
      .select()
      .eq('status', 'active')
      .order('created_at', ascending: false);

  if (posts.isEmpty) return [];

  final postIds = posts.map((post) => post['id'].toString()).toList();

  final userIds = posts
      .map((post) => post['user_id'].toString())
      .toSet()
      .toList();

  final currentUserId = _supabase.auth.currentUser?.id;

  // Fetch public authors
  final profiles = await _supabase
      .from('public_profiles')
      .select('user_id, username, display_name')
      .inFilter('user_id', userIds);

  final profileMap = {
    for (final profile in profiles)
      profile['user_id'].toString(): profile,
  };

  // Fetch participants
  final participants = await _supabase
      .from('activity_participants')
      .select('post_id, user_id')
      .inFilter('post_id', postIds);

  // Fetch likes
  final likes = await _supabase
      .from('post_likes')
      .select('post_id, user_id')
      .inFilter('post_id', postIds);

  // Fetch saved posts by current user
  final savedPosts = currentUserId == null
      ? []
      : await _supabase
          .from('saved_posts')
          .select('post_id')
          .eq('user_id', currentUserId)
          .inFilter('post_id', postIds);

  // Participant counts and joined status
  final participantCounts = <String, int>{};
  final joinedPosts = <String>{};

  for (final participant in participants) {
    final postId = participant['post_id'].toString();
    final userId = participant['user_id'].toString();

    participantCounts[postId] =
        (participantCounts[postId] ?? 0) + 1;

    if (userId == currentUserId) {
      joinedPosts.add(postId);
    }
  }

  // Like counts and liked status
  final likeCounts = <String, int>{};
  final likedPosts = <String>{};

  for (final like in likes) {
    final postId = like['post_id'].toString();
    final userId = like['user_id'].toString();

    likeCounts[postId] = (likeCounts[postId] ?? 0) + 1;

    if (userId == currentUserId) {
      likedPosts.add(postId);
    }
  }

  // Saved status
  final savedPostIds = savedPosts
      .map((post) => post['post_id'].toString())
      .toSet();

  // Combine everything into each post
  return posts.map((post) {
    final postId = post['id'].toString();

    return {
      ...post,
      'author': profileMap[post['user_id'].toString()],
      'participant_count': participantCounts[postId] ?? 0,
      'joined_by_me': joinedPosts.contains(postId),
      'like_count': likeCounts[postId] ?? 0,
      'liked_by_me': likedPosts.contains(postId),
      'saved_by_me': savedPostIds.contains(postId),
    };
  }).toList();
}

    /// Create a new thought or activity plan.
  Future<void> createPost({
    required String postType,
    required String content,
    String? activityType,
    String? activityTitle,
    String? location,
    DateTime? scheduledAt,
    int? participantLimit,
  }) async {
    final user = _supabase.auth.currentUser;

    if (user == null) {
      throw Exception('You must be logged in to create a post.');
    }

    await _supabase.from('posts').insert({
      'user_id': user.id,
      'post_type': postType,
      'content': content,
      'activity_type': activityType,
      'activity_title': activityTitle,
      'location': location,
      'scheduled_at': scheduledAt?.toIso8601String(),
      'participant_limit': participantLimit,
    });
  }
    /// Join an activity plan.
  Future<bool> joinActivity(String postId) async {
    final result = await _supabase.rpc(
      'join_activity',
      params: {
        'p_post_id': postId,
      },
    );

    return result == true;
  }

  /// Leave an activity plan.
  Future<void> leaveActivity(String postId) async {
    final user = _supabase.auth.currentUser;

    if (user == null) {
      throw Exception('You must be logged in.');
    }

    await _supabase
        .from('activity_participants')
        .delete()
        .eq('post_id', postId)
        .eq('user_id', user.id);
  }
  Future<void> toggleLike(String postId, bool isLiked) async {
  final user = _supabase.auth.currentUser;
  if (user == null) throw Exception('You must be logged in.');

  if (isLiked) {
    await _supabase
        .from('post_likes')
        .delete()
        .eq('post_id', postId)
        .eq('user_id', user.id);
  } else {
    await _supabase.from('post_likes').insert({
      'post_id': postId,
      'user_id': user.id,
    });
  }
}

Future<void> toggleSave(String postId, bool isSaved) async {
  final user = _supabase.auth.currentUser;
  if (user == null) throw Exception('You must be logged in.');

  if (isSaved) {
    await _supabase
        .from('saved_posts')
        .delete()
        .eq('post_id', postId)
        .eq('user_id', user.id);
  } else {
    await _supabase.from('saved_posts').insert({
      'post_id': postId,
      'user_id': user.id,
    });
  }
}
Future<List<Map<String, dynamic>>> fetchComments(String postId) async {
  final comments = await _supabase
      .from('post_comments')
      .select()
      .eq('post_id', postId)
      .order('created_at', ascending: true);

  if (comments.isEmpty) return [];

  final userIds = comments
      .map((comment) => comment['user_id'].toString())
      .toSet()
      .toList();

  final profiles = await _supabase
      .from('public_profiles')
      .select('user_id, username, display_name')
      .inFilter('user_id', userIds);

  final profileMap = {
    for (final profile in profiles)
      profile['user_id'].toString(): profile,
  };

  return comments.map((comment) {
    return {
      ...comment,
      'author': profileMap[comment['user_id'].toString()],
    };
  }).toList();
}

Future<void> addComment(String postId, String content) async {
  final user = _supabase.auth.currentUser;
  if (user == null) throw Exception('You must be logged in.');

  final trimmedContent = content.trim();
  if (trimmedContent.isEmpty) {
    throw Exception('Comment cannot be empty.');
  }

  await _supabase.from('post_comments').insert({
    'post_id': postId,
    'user_id': user.id,
    'content': trimmedContent,
  });
}
}

