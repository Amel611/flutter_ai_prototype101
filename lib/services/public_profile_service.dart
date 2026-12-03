
import 'package:supabase_flutter/supabase_flutter.dart';

class PublicProfileService {
  final SupabaseClient _supabase = Supabase.instance.client;

  String? get currentUserId => _supabase.auth.currentUser?.id;

  Future<Map<String, dynamic>> fetchProfile(String userId) async {
    final result = await _supabase.rpc(
      'get_public_profile',
      params: {'p_user_id': userId},
    );

    if (result == null) {
      throw Exception('This profile could not be found.');
    }

    return Map<String, dynamic>.from(result as Map);
  }

  Future<bool> isFollowing(String userId) async {
    final currentId = currentUserId;
    if (currentId == null || currentId == userId) return false;

    final row = await _supabase
        .from('follows')
        .select('id')
        .eq('follower_id', currentId)
        .eq('following_id', userId)
        .maybeSingle();

    return row != null;
  }

  Future<void> follow(String userId) async {
    final currentId = currentUserId;
    if (currentId == null) throw Exception('Please sign in first.');
    if (currentId == userId) {
      throw Exception('You cannot follow yourself.');
    }

    await _supabase.from('follows').insert({
      'follower_id': currentId,
      'following_id': userId,
    });
  }

  Future<void> unfollow(String userId) async {
    final currentId = currentUserId;
    if (currentId == null) throw Exception('Please sign in first.');

    await _supabase
        .from('follows')
        .delete()
        .eq('follower_id', currentId)
        .eq('following_id', userId);
  }

  /// Search registered public profiles by username or display name.
  /// This searches all public profiles, not just people who have posted.
  Future<List<Map<String, dynamic>>> searchUsers(String query) async {
    final trimmedQuery = query.trim();
    if (trimmedQuery.isEmpty) return [];

    final pattern = '%$trimmedQuery%';

    final results = await Future.wait([
      _supabase
          .from('public_profiles')
          .select('user_id, username, display_name')
          .ilike('username', pattern)
          .limit(30),
      _supabase
          .from('public_profiles')
          .select('user_id, username, display_name')
          .ilike('display_name', pattern)
          .limit(30),
    ]);

    final uniqueUsers = <String, Map<String, dynamic>>{};
    for (final rows in results) {
      for (final row in rows) {
        final user = Map<String, dynamic>.from(row);
        final id = user['user_id']?.toString();
        if (id != null) uniqueUsers[id] = user;
      }
    }

    return uniqueUsers.values.toList()
      ..sort((a, b) {
        final aName = (a['display_name'] ?? a['username'] ?? '')
            .toString()
            .toLowerCase();
        final bName = (b['display_name'] ?? b['username'] ?? '')
            .toString()
            .toLowerCase();
        return aName.compareTo(bName);
      });
  }

  Future<List<Map<String, dynamic>>> fetchConnections({
    required String userId,
    required bool followers,
  }) async {
    final rows = followers
        ? await _supabase
            .from('follows')
            .select('follower_id')
            .eq('following_id', userId)
        : await _supabase
            .from('follows')
            .select('following_id')
            .eq('follower_id', userId);

    final ids = rows
        .map((row) => (followers
                ? row['follower_id']
                : row['following_id'])
            .toString())
        .toSet()
        .toList();

    if (ids.isEmpty) return [];

    final profiles = await _supabase
        .from('public_profiles')
        .select('user_id, username, display_name')
        .inFilter('user_id', ids);

    return profiles
        .map((row) => Map<String, dynamic>.from(row))
        .toList();
  }
}
