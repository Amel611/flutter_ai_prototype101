import 'package:supabase_flutter/supabase_flutter.dart';

class AvatarService {
  final SupabaseClient _supabase = Supabase.instance.client;

  static const List<String> availableAvatars = [
    'dragon',
    'phoenix',
    'penguin',
    'bunny',
  ];

  /// Get the currently selected avatar for the logged-in user.
  Future<Map<String, dynamic>?> getUserAvatar() async {
    final user = _supabase.auth.currentUser;

    if (user == null) {
      throw Exception('Please log in first.');
    }

    try {
      final response = await _supabase
          .from('user_avatars')
          .select('avatar_type, avatar_stage, selected_at, updated_at')
          .eq('user_id', user.id)
          .maybeSingle();

      if (response == null) {
        return null;
      }

      return Map<String, dynamic>.from(response);
    } catch (e) {
      throw Exception('Could not load avatar: $e');
    }
  }

  /// Load the current user's level.
  Future<int> getUserLevel() async {
    final user = _supabase.auth.currentUser;

    if (user == null) {
      throw Exception('Please log in first.');
    }

    try {
      final response = await _supabase
          .from('user_xp')
          .select('level')
          .eq('user_id', user.id)
          .maybeSingle();

      if (response == null) {
        return 1;
      }

      return (response['level'] as num).toInt();
    } catch (e) {
      throw Exception('Could not load user level: $e');
    }
  }

  /// Load the current user's total XP.
  Future<int> getTotalXp() async {
    final user = _supabase.auth.currentUser;

    if (user == null) {
      throw Exception('Please log in first.');
    }

    try {
      final response = await _supabase
          .from('user_xp')
          .select('total_xp')
          .eq('user_id', user.id)
          .maybeSingle();

      if (response == null) {
        return 0;
      }

      return (response['total_xp'] as num).toInt();
    } catch (e) {
      throw Exception('Could not load total XP: $e');
    }
  }

  /// Select an avatar for the current user.
  ///
  /// The database trigger initializes avatar_stage automatically
  /// based on the user's current level.
  /// Avatar selection is permanent and cannot be duplicated.
  Future<void> selectAvatar(String avatarType) async {
    final user = _supabase.auth.currentUser;

    if (user == null) {
      throw Exception('Please log in first.');
    }

    if (!availableAvatars.contains(avatarType)) {
      throw Exception('Invalid avatar type.');
    }

    try {
      // Check whether the user has already selected an avatar.
      final existing = await _supabase
          .from('user_avatars')
          .select('user_id')
          .eq('user_id', user.id)
          .maybeSingle();

      if (existing != null) {
        throw Exception('You have already selected an avatar.');
      }

      // Insert the avatar.
      // The database trigger initializes the evolution stage.
      await _supabase.from('user_avatars').insert({
        'user_id': user.id,
        'avatar_type': avatarType,
      });
    } catch (e) {
      throw Exception('Could not select avatar: $e');
    }
  }
}