import 'dart:convert';
import 'package:http/http.dart' as http;
import 'api_config.dart';
import 'auth_service.dart' show ApiException;
import 'token_storage.dart';

class Contact {
  final int id;
  final String fullName;
  final String email;
  final String? photoUrl;

  Contact({required this.id, required this.fullName, required this.email, required this.photoUrl});

  factory Contact.fromJson(Map<String, dynamic> json) {
    return Contact(
      id: json['id'] as int,
      fullName: json['full_name'] as String? ?? '',
      email: json['email'] as String? ?? '',
      photoUrl: json['photo'] as String?,
    );
  }
}

class Conversation {
  final int id;
  final Contact? contact;
  final String itemTitle;
  final String? lastMessageText;
  final DateTime? lastMessageAt;
  final int unreadCount;

  Conversation({
    required this.id,
    required this.contact,
    required this.itemTitle,
    required this.lastMessageText,
    required this.lastMessageAt,
    required this.unreadCount,
  });

  factory Conversation.fromJson(Map<String, dynamic> json) {
    final lastMessage = json['last_message'] as Map<String, dynamic>?;
    return Conversation(
      id: json['id'] as int,
      contact: json['contact'] != null ? Contact.fromJson(json['contact'] as Map<String, dynamic>) : null,
      itemTitle: json['item_title'] as String? ?? '',
      lastMessageText: lastMessage?['text'] as String?,
      lastMessageAt: lastMessage?['created_at'] != null ? DateTime.parse(lastMessage!['created_at'] as String) : null,
      unreadCount: json['unread_count'] as int? ?? 0,
    );
  }
}

class ChatMessage {
  final int id;
  final String text;
  final DateTime createdAt;
  final bool isRead;
  final bool senderIsMe;

  ChatMessage({
    required this.id,
    required this.text,
    required this.createdAt,
    required this.isRead,
    required this.senderIsMe,
  });

  factory ChatMessage.fromJson(Map<String, dynamic> json) {
    return ChatMessage(
      id: json['id'] as int,
      text: json['text'] as String? ?? '',
      createdAt: DateTime.parse(json['created_at'] as String),
      isRead: json['is_read'] as bool? ?? false,
      senderIsMe: json['sender_is_me'] as bool? ?? false,
    );
  }
}

// Turns a DateTime into a short relative label like "10 min", "2h", "3j" —
// matches the compact time format shown in messages_screen.dart's rows.
String formatRelativeTime(DateTime dateTime) {
  final diff = DateTime.now().difference(dateTime);
  if (diff.inMinutes < 1) return 'à l\'instant';
  if (diff.inMinutes < 60) return '${diff.inMinutes} min';
  if (diff.inHours < 24) return '${diff.inHours}h';
  if (diff.inDays < 7) return '${diff.inDays}j';
  return '${dateTime.day.toString().padLeft(2, '0')}/${dateTime.month.toString().padLeft(2, '0')}';
}

class MessagingService {
  static Future<Map<String, String>> _authHeaders() async {
    final token = await TokenStorage.getAccessToken();
    if (token == null || token.isEmpty) {
      // Without this check, a missing token silently becomes the literal
      // string "Bearer null" sent to the server, which the backend then
      // rejects with a confusing "token_not_valid" error instead of a
      // clear "you're not logged in" message.
      throw ApiException('Votre session a expiré. Veuillez vous reconnecter.');
    }
    return {'Authorization': 'Bearer $token', 'Content-Type': 'application/json'};
  }

  // Matches GET /api/messaging/conversations/ — messages_screen.dart's list.
  static Future<List<Conversation>> getConversations() async {
    final uri = Uri.parse('${ApiConfig.baseUrl}/api/messaging/conversations/');
    http.Response response;
    try {
      response = await http.get(uri, headers: await _authHeaders()).timeout(const Duration(seconds: 15));
    } catch (_) {
      throw ApiException(
        "Impossible de contacter le serveur. Vérifiez que le backend "
        "Django est démarré et que l'adresse dans ApiConfig est correcte.",
      );
    }

    if (response.statusCode == 200) {
      final list = jsonDecode(response.body) as List;
      return list.map((e) => Conversation.fromJson(e as Map<String, dynamic>)).toList();
    }
    throw ApiException(_extractErrorMessage(_tryDecode(response.body)));
  }

  // Sums unread_count across every conversation — used by AppBottomNav
  // to show a badge on the Messages tab. No new backend endpoint needed:
  // GET /api/messaging/conversations/ already returns each conversation's
  // unread_count, so this just adds them up.
  static Future<int> getTotalUnreadCount() async {
    final conversations = await getConversations();
    return conversations.fold<int>(0, (sum, c) => sum + c.unreadCount);
  }

  // Matches POST /api/messaging/conversations/start/ — returns the same
  // conversation_id if one already exists with that recipient. Pass
  // EITHER recipientId (preferred — what item_detail_screen.dart has via
  // Item.owner.id) OR recipientEmail.
  static Future<int> startConversation({
    int? recipientId,
    String? recipientEmail,
    String itemTitle = '',
  }) async {
    assert(recipientId != null || recipientEmail != null, 'Pass recipientId or recipientEmail');

    final uri = Uri.parse('${ApiConfig.baseUrl}/api/messaging/conversations/start/');
    http.Response response;
    try {
      response = await http
          .post(
            uri,
            headers: await _authHeaders(),
            body: jsonEncode({
              'recipient_id': ?recipientId,
              'recipient_email': ?recipientEmail,
              'item_title': itemTitle,
            }),
          )
          .timeout(const Duration(seconds: 15));
    } catch (_) {
      throw ApiException(
        "Impossible de contacter le serveur. Vérifiez que le backend "
        "Django est démarré et que l'adresse dans ApiConfig est correcte.",
      );
    }

    final body = _tryDecode(response.body);
    if (response.statusCode == 200 || response.statusCode == 201) {
      return body['conversation_id'] as int;
    }
    throw ApiException(_extractErrorMessage(body));
  }

  // Matches GET /api/messaging/conversations/<id>/messages/ — also marks
  // the other person's messages as read, server-side.
  static Future<List<ChatMessage>> getMessages(int conversationId) async {
    final uri = Uri.parse('${ApiConfig.baseUrl}/api/messaging/conversations/$conversationId/messages/');
    http.Response response;
    try {
      response = await http.get(uri, headers: await _authHeaders()).timeout(const Duration(seconds: 15));
    } catch (_) {
      throw ApiException(
        "Impossible de contacter le serveur. Vérifiez que le backend "
        "Django est démarré et que l'adresse dans ApiConfig est correcte.",
      );
    }

    if (response.statusCode == 200) {
      final list = jsonDecode(response.body) as List;
      return list.map((e) => ChatMessage.fromJson(e as Map<String, dynamic>)).toList();
    }
    if (response.statusCode == 404) {
      throw ApiException("Cette conversation n'existe pas ou ne vous appartient pas.");
    }
    throw ApiException(_extractErrorMessage(_tryDecode(response.body)));
  }

  // Matches POST /api/messaging/conversations/<id>/messages/.
  static Future<ChatMessage> sendMessage(int conversationId, String text) async {
    final uri = Uri.parse('${ApiConfig.baseUrl}/api/messaging/conversations/$conversationId/messages/');
    http.Response response;
    try {
      response = await http
          .post(uri, headers: await _authHeaders(), body: jsonEncode({'text': text}))
          .timeout(const Duration(seconds: 15));
    } catch (_) {
      throw ApiException(
        "Impossible de contacter le serveur. Vérifiez que le backend "
        "Django est démarré et que l'adresse dans ApiConfig est correcte.",
      );
    }

    if (response.statusCode == 201) {
      return ChatMessage.fromJson(jsonDecode(response.body) as Map<String, dynamic>);
    }
    throw ApiException(_extractErrorMessage(_tryDecode(response.body)));
  }

  // Matches GET /api/messaging/conversations/<id>/ — chat_screen.dart
  // calls this on open to get authoritative contact info (name + photo),
  // rather than only trusting whatever was passed in via navigation
  // (which isn't available at all when arriving via "Contacter" from
  // item_detail_screen.dart).
  static Future<Conversation> getConversationDetail(int conversationId) async {
    final uri = Uri.parse('${ApiConfig.baseUrl}/api/messaging/conversations/$conversationId/');
    http.Response response;
    try {
      response = await http.get(uri, headers: await _authHeaders()).timeout(const Duration(seconds: 15));
    } catch (_) {
      throw ApiException(
        "Impossible de contacter le serveur. Vérifiez que le backend "
        "Django est démarré et que l'adresse dans ApiConfig est correcte.",
      );
    }

    if (response.statusCode == 200) {
      return Conversation.fromJson(jsonDecode(response.body) as Map<String, dynamic>);
    }
    if (response.statusCode == 404) {
      throw ApiException("Cette conversation n'existe pas ou ne vous appartient pas.");
    }
    throw ApiException(_extractErrorMessage(_tryDecode(response.body)));
  }

  // Matches DELETE /api/messaging/conversations/<id>/ — "Supprimer" on
  // messages_screen.dart. Only hides it for the current user; the other
  // participant keeps their side untouched (see the backend view for
  // the full explanation).
  static Future<void> deleteConversation(int conversationId) async {
    final uri = Uri.parse('${ApiConfig.baseUrl}/api/messaging/conversations/$conversationId/');
    http.Response response;
    try {
      response = await http.delete(uri, headers: await _authHeaders()).timeout(const Duration(seconds: 15));
    } catch (_) {
      throw ApiException(
        "Impossible de contacter le serveur. Vérifiez que le backend "
        "Django est démarré et que l'adresse dans ApiConfig est correcte.",
      );
    }

    if (response.statusCode == 204) return;
    throw ApiException(_extractErrorMessage(_tryDecode(response.body)));
  }

  static Map<String, dynamic> _tryDecode(String raw) {
    try {
      final decoded = jsonDecode(raw);
      if (decoded is Map<String, dynamic>) return decoded;
      return {};
    } catch (_) {
      return {};
    }
  }

  static String _extractErrorMessage(Map<String, dynamic> body) {
    for (final value in body.values) {
      if (value is List && value.isNotEmpty) return value.first.toString();
      if (value is String) return value;
    }
    return "Une erreur est survenue. Veuillez réessayer.";
  }
}