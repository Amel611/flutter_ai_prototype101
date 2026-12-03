
import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class MessagingService {
  final SupabaseClient _supabase = Supabase.instance.client;

  String get _currentUserId {
    final user = _supabase.auth.currentUser;

    if (user == null) {
      throw Exception('You must be logged in to use messaging.');
    }

    return user.id;
  }

  // ---------------------------------------------------------
  // INBOX
  // ---------------------------------------------------------

  Future<List<Map<String, dynamic>>> fetchInbox() async {
    final userId = _currentUserId;

    final memberships = await _supabase
        .from('conversation_members')
        .select('conversation_id')
        .eq('user_id', userId);

    final conversationIds = memberships
        .map((item) => item['conversation_id'] as String)
        .toList();

    if (conversationIds.isEmpty) return [];

    final conversations = await _supabase
        .from('conversations')
        .select()
        .inFilter('id', conversationIds)
        .order('last_message_at', ascending: false);

    final results = <Map<String, dynamic>>[];

    for (final item in conversations) {
      final conversation = Map<String, dynamic>.from(item);

      final isGroup = conversation['conversation_type'] == 'group';
      final isAccepted =
          conversation['request_status'] == 'accepted';

      if (!isGroup && !isAccepted) continue;

      if (isGroup) {
        final members = await _supabase
            .from('conversation_members')
            .select('user_id')
            .eq('conversation_id', conversation['id']);

        conversation['member_count'] = members.length;
      } else {
        conversation['other_user'] =
            await _fetchOtherUser(conversation);
      }

      final lastMessages = await _supabase
          .from('messages')
          .select('content, sender_id, created_at')
          .eq('conversation_id', conversation['id'])
          .order('created_at', ascending: false)
          .limit(1);

      conversation['last_message'] =
          lastMessages.isNotEmpty ? lastMessages.first : null;

      results.add(conversation);
    }

    return results;
  }

  // ---------------------------------------------------------
  // MESSAGE REQUESTS
  // ---------------------------------------------------------

  Future<List<Map<String, dynamic>>> fetchMessageRequests() async {
    final userId = _currentUserId;

    final incoming = await _supabase
        .from('conversations')
        .select()
        .eq('conversation_type', 'direct')
        .eq('recipient_id', userId)
        .eq('request_status', 'pending');

    final outgoing = await _supabase
        .from('conversations')
        .select()
        .eq('conversation_type', 'direct')
        .eq('requested_by', userId)
        .eq('request_status', 'pending');

    final requests = <Map<String, dynamic>>[];
    final seenIds = <String>{};

    for (final item in [...incoming, ...outgoing]) {
      final request = Map<String, dynamic>.from(item);
      final id = request['id'] as String;

      if (!seenIds.add(id)) continue;

      request['is_incoming'] = request['recipient_id'] == userId;
      request['other_user'] = await _fetchOtherUser(request);

      final messages = await _supabase
          .from('messages')
          .select('content, created_at, sender_id')
          .eq('conversation_id', id)
          .order('created_at', ascending: true)
          .limit(1);

      request['initial_message'] =
          messages.isNotEmpty ? messages.first : null;

      requests.add(request);
    }

    requests.sort((a, b) {
      final aDate =
          DateTime.tryParse(a['created_at'] ?? '') ?? DateTime(2000);
      final bDate =
          DateTime.tryParse(b['created_at'] ?? '') ?? DateTime(2000);

      return bDate.compareTo(aDate);
    });

    return requests;
  }

  Future<String> createMessageRequest({
    required String recipientId,
    required String message,
  }) async {
    final result = await _supabase.rpc(
      'create_direct_message_request',
      params: {
        'p_recipient_id': recipientId,
        'p_message': message.trim(),
      },
    );

    return result.toString();
  }

  Future<void> respondToMessageRequest({
    required String conversationId,
    required bool accept,
  }) async {
    await _supabase.rpc(
      'respond_to_message_request',
      params: {
        'p_conversation_id': conversationId,
        'p_accept': accept,
      },
    );
  }

  // ---------------------------------------------------------
  // FIND EXISTING DIRECT CONVERSATION
  // ---------------------------------------------------------

  /// Finds an existing direct conversation between the current
  /// user and another user.
  ///
  /// Accepted conversations are preferred over pending requests.
  /// This prevents duplicate message requests from profile pages.
  Future<Map<String, dynamic>?> findDirectConversationWithUser(
    String otherUserId,
  ) async {
    final currentUserId = _currentUserId;

    final rows = await _supabase
        .from('conversations')
        .select()
        .eq('conversation_type', 'direct')
        .or(
          'and(requested_by.eq.$currentUserId,recipient_id.eq.$otherUserId),'
          'and(requested_by.eq.$otherUserId,recipient_id.eq.$currentUserId)',
        )
        .order('created_at', ascending: false);

    if (rows.isEmpty) return null;

    final conversations = rows
        .map((row) => Map<String, dynamic>.from(row))
        .toList();

    conversations.sort((a, b) {
      final aAccepted = a['request_status'] == 'accepted';
      final bAccepted = b['request_status'] == 'accepted';

      if (aAccepted == bAccepted) return 0;
      return aAccepted ? -1 : 1;
    });

    final conversation = conversations.first;
    conversation['other_user'] = await _fetchOtherUser(conversation);

    return conversation;
  }

  // ---------------------------------------------------------
  // CHAT MESSAGES
  // ---------------------------------------------------------

  Future<List<Map<String, dynamic>>> fetchMessages(
    String conversationId,
  ) async {
    final messages = await _supabase
        .from('messages')
        .select()
        .eq('conversation_id', conversationId)
        .order('created_at', ascending: true);

    return messages
        .map((item) => Map<String, dynamic>.from(item))
        .toList();
  }

  Future<void> sendMessage({
    required String conversationId,
    required String content,
  }) async {
    final trimmedContent = content.trim();

    if (trimmedContent.isEmpty) {
      throw Exception('Message cannot be empty.');
    }

    await _supabase.from('messages').insert({
      'conversation_id': conversationId,
      'sender_id': _currentUserId,
      'content': trimmedContent,
    });
  }

  RealtimeChannel subscribeToMessages({
    required String conversationId,
    required VoidCallback onChange,
  }) {
    return _supabase
        .channel('messages_$conversationId')
        .onPostgresChanges(
          event: PostgresChangeEvent.all,
          schema: 'public',
          table: 'messages',
          filter: PostgresChangeFilter(
            type: PostgresChangeFilterType.eq,
            column: 'conversation_id',
            value: conversationId,
          ),
          callback: (payload) {
            onChange();
          },
        )
        .subscribe();
  }

  Future<void> unsubscribe(RealtimeChannel channel) async {
    await _supabase.removeChannel(channel);
  }

  // ---------------------------------------------------------
  // GROUPS
  // ---------------------------------------------------------

  Future<String> createGroup({
    required String name,
    String? description,
    required String visibility,
  }) async {
    final result = await _supabase.rpc(
      'create_wellness_group',
      params: {
        'p_name': name.trim(),
        'p_description': description?.trim() ?? '',
        'p_visibility': visibility,
      },
    );

    return result.toString();
  }

  Future<List<Map<String, dynamic>>> fetchPublicGroups() async {
    final groups = await _supabase
        .from('conversations')
        .select()
        .eq('conversation_type', 'group')
        .eq('visibility', 'public')
        .order('created_at', ascending: false);

    return groups
        .map((item) => Map<String, dynamic>.from(item))
        .toList();
  }

  Future<void> joinPublicGroup(String conversationId) async {
    await _supabase.rpc(
      'join_public_group',
      params: {
        'p_conversation_id': conversationId,
      },
    );
  }

  Future<String> inviteToGroup({
    required String conversationId,
    required String invitedUserId,
  }) async {
    final result = await _supabase.rpc(
      'invite_to_wellness_group',
      params: {
        'p_conversation_id': conversationId,
        'p_invited_user_id': invitedUserId,
      },
    );

    return result.toString();
  }

  Future<List<Map<String, dynamic>>> fetchGroupInvitations() async {
    final invitations = await _supabase
        .from('group_invitations')
        .select()
        .eq('invited_user_id', _currentUserId)
        .eq('status', 'pending')
        .order('created_at', ascending: false);

    final results = <Map<String, dynamic>>[];

    for (final item in invitations) {
      final invitation = Map<String, dynamic>.from(item);

      final group = await _supabase
          .from('conversations')
          .select('id, name, description, visibility')
          .eq('id', invitation['conversation_id'])
          .maybeSingle();

      invitation['group'] = group;
      results.add(invitation);
    }

    return results;
  }

  Future<void> respondToGroupInvitation({
    required String invitationId,
    required bool accept,
  }) async {
    await _supabase.rpc(
      'respond_to_group_invitation',
      params: {
        'p_invitation_id': invitationId,
        'p_accept': accept,
      },
    );
  }

  Future<void> leaveGroup(String conversationId) async {
    await _supabase.rpc(
      'leave_wellness_group',
      params: {
        'p_conversation_id': conversationId,
      },
    );
  }

  // ---------------------------------------------------------
  // FOLLOW / UNFOLLOW
  // ---------------------------------------------------------

  Future<void> followUser(String targetUserId) async {
    if (targetUserId == _currentUserId) {
      throw Exception('You cannot follow yourself.');
    }

    await _supabase.from('follows').insert({
      'follower_id': _currentUserId,
      'following_id': targetUserId,
    });
  }

  Future<void> unfollowUser(String targetUserId) async {
    await _supabase
        .from('follows')
        .delete()
        .eq('follower_id', _currentUserId)
        .eq('following_id', targetUserId);
  }

  Future<bool> isFollowing(String targetUserId) async {
    final result = await _supabase
        .from('follows')
        .select('id')
        .eq('follower_id', _currentUserId)
        .eq('following_id', targetUserId)
        .maybeSingle();

    return result != null;
  }

  // ---------------------------------------------------------
  // USER PROFILE LOOKUP
  // ---------------------------------------------------------

  Future<Map<String, dynamic>?> _fetchOtherUser(
    Map<String, dynamic> conversation,
  ) async {
    final userId = _currentUserId;

    final otherUserId =
        conversation['requested_by'] == userId
            ? conversation['recipient_id']
            : conversation['requested_by'];

    if (otherUserId == null) return null;

    final profile = await _supabase
        .from('public_profiles')
        .select('user_id, username, display_name')
        .eq('user_id', otherUserId)
        .maybeSingle();

    return profile == null
        ? null
        : Map<String, dynamic>.from(profile);
  }
}
