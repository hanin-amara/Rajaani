import 'dart:convert';
import 'dart:io';
import 'package:http/http.dart' as http;
import 'api_config.dart';
import 'auth_service.dart' show ApiException;
import 'token_storage.dart';

class ItemOwner {
  final int id;
  final String fullName;
  ItemOwner({required this.id, required this.fullName});

  factory ItemOwner.fromJson(Map<String, dynamic> json) {
    return ItemOwner(id: json['id'] as int, fullName: json['full_name'] as String? ?? '');
  }
}

class ItemPhoto {
  final int id;
  final String imageUrl;
  ItemPhoto({required this.id, required this.imageUrl});

  factory ItemPhoto.fromJson(Map<String, dynamic> json) {
    return ItemPhoto(id: json['id'] as int, imageUrl: json['image'] as String? ?? '');
  }
}

class Item {
  final int id;
  final String status; // 'perdu' or 'trouve'
  final String statusDisplay; // 'Perdu' or 'Trouvé'
  final String title;
  final String description;
  final String category;
  final String color;
  final String location;
  final DateTime date;
  final DateTime createdAt;
  final bool isResolved;
  // Only set on results of a photo search (0.0–1.0, higher = more
  // visually similar) — null for every normal feed/search item.
  final double? similarity;
  final ItemOwner? owner;
  final List<ItemPhoto> photos;

  Item({
    required this.id,
    required this.status,
    required this.statusDisplay,
    required this.title,
    required this.description,
    required this.category,
    required this.color,
    required this.location,
    required this.date,
    required this.createdAt,
    required this.isResolved,
    this.similarity,
    required this.owner,
    required this.photos,
  });

  factory Item.fromJson(Map<String, dynamic> json) {
    return Item(
      id: json['id'] as int,
      status: json['status'] as String? ?? '',
      statusDisplay: json['status_display'] as String? ?? '',
      title: json['title'] as String? ?? '',
      description: json['description'] as String? ?? '',
      category: json['category'] as String? ?? '',
      color: json['color'] as String? ?? '',
      location: json['location'] as String? ?? '',
      date: DateTime.parse(json['date'] as String),
      createdAt: DateTime.parse(json['created_at'] as String),
      isResolved: json['is_resolved'] as bool? ?? false,
      similarity: (json['similarity'] as num?)?.toDouble(),
      owner: json['owner'] != null ? ItemOwner.fromJson(json['owner'] as Map<String, dynamic>) : null,
      photos: (json['photos'] as List? ?? [])
          .map((e) => ItemPhoto.fromJson(e as Map<String, dynamic>))
          .toList(),
    );
  }
}

class ItemsService {
  static Future<Map<String, String>> _authHeaders() async {
    final token = await TokenStorage.getAccessToken();
    if (token == null || token.isEmpty) {
      throw ApiException('Votre session a expiré. Veuillez vous reconnecter.');
    }
    return {'Authorization': 'Bearer $token'};
  }

  // Matches GET /api/items/ — public, no login required. Used by both
  // home_screen.dart's feed and search_screen.dart's results.
  static Future<List<Item>> getItems({String? status, String? category, String? query}) async {
    final params = <String, String>{};
    if (status != null && status.isNotEmpty) params['status'] = status;
    if (category != null && category.isNotEmpty && category != 'tous') params['category'] = category;
    if (query != null && query.isNotEmpty) params['q'] = query;

    final uri = Uri.parse('${ApiConfig.baseUrl}/api/items/').replace(queryParameters: params.isEmpty ? null : params);

    http.Response response;
    try {
      response = await http.get(uri).timeout(const Duration(seconds: 15));
    } catch (_) {
      throw ApiException(
        "Impossible de contacter le serveur. Vérifiez que le backend "
        "Django est démarré et que l'adresse dans ApiConfig est correcte.",
      );
    }

    if (response.statusCode == 200) {
      final list = jsonDecode(response.body) as List;
      return list.map((e) => Item.fromJson(e as Map<String, dynamic>)).toList();
    }
    throw ApiException(_extractErrorMessage(_tryDecode(response.body)));
  }

  // Matches POST /api/items/ — "Publier l'annonce" on declare_item_screen.dart.
  static Future<Item> createItem({
    required String status, // 'perdu' or 'trouve'
    required String title,
    required String description,
    required String category,
    required String color,
    required String location,
    required DateTime date,
    required List<File> photos,
  }) async {
    final uri = Uri.parse('${ApiConfig.baseUrl}/api/items/');
    final request = http.MultipartRequest('POST', uri);
    request.headers.addAll(await _authHeaders());

    request.fields['status'] = status;
    request.fields['title'] = title;
    request.fields['description'] = description;
    request.fields['category'] = category;
    request.fields['color'] = color;
    request.fields['location'] = location;
    // Backend expects YYYY-MM-DD (a plain DateField).
    request.fields['date'] =
        '${date.year.toString().padLeft(4, '0')}-${date.month.toString().padLeft(2, '0')}-${date.day.toString().padLeft(2, '0')}';

    // Repeating the same field name "photos" for each file is how
    // Django's request.FILES.getlist("photos") receives a list.
    for (final photo in photos) {
      request.files.add(await http.MultipartFile.fromPath('photos', photo.path));
    }

    http.StreamedResponse streamed;
    try {
      streamed = await request.send().timeout(const Duration(seconds: 30));
    } catch (_) {
      throw ApiException(
        "Impossible de contacter le serveur. Vérifiez que le backend "
        "Django est démarré et que l'adresse dans ApiConfig est correcte.",
      );
    }

    final response = await http.Response.fromStream(streamed);
    if (response.statusCode == 201) {
      return Item.fromJson(jsonDecode(response.body) as Map<String, dynamic>);
    }
    throw ApiException(_extractErrorMessage(_tryDecode(response.body)));
  }

  // Matches POST /api/items/search-by-photo/ — the CLIP-based visual
  // search behind "Analyse visuelle par IA". Returns items ranked by
  // visual similarity, each with a `similarity` score.
  static Future<List<Item>> searchByPhoto(File photo) async {
    final uri = Uri.parse('${ApiConfig.baseUrl}/api/items/search-by-photo/');
    final request = http.MultipartRequest('POST', uri);
    request.files.add(await http.MultipartFile.fromPath('photo', photo.path));

    http.StreamedResponse streamed;
    try {
      // Generous timeout: the FIRST request after the server starts has
      // to load the CLIP model into memory, which can take a while.
      streamed = await request.send().timeout(const Duration(seconds: 90));
    } catch (_) {
      throw ApiException(
        "Impossible de contacter le serveur. Vérifiez que le backend "
        "Django est démarré et que l'adresse dans ApiConfig est correcte.",
      );
    }

    final response = await http.Response.fromStream(streamed);
    if (response.statusCode == 200) {
      final list = jsonDecode(response.body) as List;
      return list.map((e) => Item.fromJson(e as Map<String, dynamic>)).toList();
    }
    throw ApiException(_extractErrorMessage(_tryDecode(response.body)));
  }

  // Matches GET /api/items/mine/ — "Mes publications".
  static Future<List<Item>> getMyItems() async {
    final uri = Uri.parse('${ApiConfig.baseUrl}/api/items/mine/');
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
      return list.map((e) => Item.fromJson(e as Map<String, dynamic>)).toList();
    }
    throw ApiException(_extractErrorMessage(_tryDecode(response.body)));
  }

  // Matches PATCH /api/items/<id>/ — editing an item from "Mes
  // publications". Every field is optional (partial update) — pass only
  // what changed. newPhotos are ADDED to the existing ones;
  // removePhotoIds deletes specific existing photos by id.
  static Future<Item> updateItem({
    required int itemId,
    String? status,
    String? title,
    String? description,
    String? category,
    String? color,
    String? location,
    DateTime? date,
    bool? isResolved,
    List<File> newPhotos = const [],
    List<int> removePhotoIds = const [],
  }) async {
    final uri = Uri.parse('${ApiConfig.baseUrl}/api/items/$itemId/');
    final request = http.MultipartRequest('PATCH', uri);
    request.headers.addAll(await _authHeaders());

    if (status != null) request.fields['status'] = status;
    if (title != null) request.fields['title'] = title;
    if (description != null) request.fields['description'] = description;
    if (category != null) request.fields['category'] = category;
    if (color != null) request.fields['color'] = color;
    if (location != null) request.fields['location'] = location;
    if (isResolved != null) request.fields['is_resolved'] = isResolved.toString();
    if (date != null) {
      request.fields['date'] =
          '${date.year.toString().padLeft(4, '0')}-${date.month.toString().padLeft(2, '0')}-${date.day.toString().padLeft(2, '0')}';
    }
    if (removePhotoIds.isNotEmpty) {
      request.fields['remove_photo_ids'] = removePhotoIds.join(',');
    }
    for (final photo in newPhotos) {
      request.files.add(await http.MultipartFile.fromPath('photos', photo.path));
    }

    http.StreamedResponse streamed;
    try {
      streamed = await request.send().timeout(const Duration(seconds: 30));
    } catch (_) {
      throw ApiException(
        "Impossible de contacter le serveur. Vérifiez que le backend "
        "Django est démarré et que l'adresse dans ApiConfig est correcte.",
      );
    }

    final response = await http.Response.fromStream(streamed);
    if (response.statusCode == 200) {
      return Item.fromJson(jsonDecode(response.body) as Map<String, dynamic>);
    }
    throw ApiException(_extractErrorMessage(_tryDecode(response.body)));
  }

  // Matches DELETE /api/items/<id>/.
  static Future<void> deleteItem(int itemId) async {
    final uri = Uri.parse('${ApiConfig.baseUrl}/api/items/$itemId/');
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