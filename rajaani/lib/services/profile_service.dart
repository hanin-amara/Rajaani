import 'dart:convert';
import 'dart:io';
import 'package:http/http.dart' as http;
import 'api_config.dart';
import 'auth_service.dart' show ApiException;
import 'token_storage.dart';

// What GET/PUT /api/profile/ returns.
class ProfileResult {
  final String fullName;
  final String email;
  final String phoneNumber;
  final String address;
  final String governorate;
  final String? photoUrl;

  ProfileResult({
    required this.fullName,
    required this.email,
    required this.phoneNumber,
    required this.address,
    required this.governorate,
    required this.photoUrl,
  });

  factory ProfileResult.fromJson(Map<String, dynamic> json) {
    return ProfileResult(
      fullName: json['full_name'] as String? ?? '',
      email: json['email'] as String? ?? '',
      phoneNumber: json['phone_number'] as String? ?? '',
      address: json['address'] as String? ?? '',
      governorate: json['governorate'] as String? ?? '',
      photoUrl: json['photo'] as String?,
    );
  }
}

class ProfileService {
  static Future<Map<String, String>> _authHeaders() async {
    final token = await TokenStorage.getAccessToken();
    if (token == null || token.isEmpty) {
      throw ApiException('Votre session a expiré. Veuillez vous reconnecter.');
    }
    return {'Authorization': 'Bearer $token'};
  }

  // Matches GET /api/profile/ — auto-creates an empty profile server-side
  // on first call, so this never 404s for a logged-in user.
  static Future<ProfileResult> getProfile() async {
    final uri = Uri.parse('${ApiConfig.baseUrl}/api/profile/');
    http.Response response;
    try {
      response = await http
          .get(uri, headers: await _authHeaders())
          .timeout(const Duration(seconds: 15));
    } catch (_) {
      throw ApiException(
        "Impossible de contacter le serveur. Vérifiez que le backend "
        "Django est démarré et que l'adresse dans ApiConfig est correcte.",
      );
    }

    if (response.statusCode == 200) {
      return ProfileResult.fromJson(jsonDecode(response.body) as Map<String, dynamic>);
    }
    throw ApiException(_extractErrorMessage(_tryDecode(response.body)));
  }

  // Matches PUT /api/profile/. Pass a File for `photo` only when the user
  // picked a new one — omitting it leaves the existing photo untouched.
  static Future<ProfileResult> updateProfile({
    required String fullName,
    required String email,
    required String phoneNumber,
    required String address,
    required String governorate,
    File? photo,
  }) async {
    final uri = Uri.parse('${ApiConfig.baseUrl}/api/profile/');
    final request = http.MultipartRequest('PUT', uri);
    request.headers.addAll(await _authHeaders());
    request.fields['full_name'] = fullName;
    request.fields['email'] = email;
    request.fields['phone_number'] = phoneNumber;
    request.fields['address'] = address;
    request.fields['governorate'] = governorate;

    if (photo != null) {
      request.files.add(await http.MultipartFile.fromPath('photo', photo.path));
    }

    http.StreamedResponse streamed;
    try {
      streamed = await request.send().timeout(const Duration(seconds: 20));
    } catch (_) {
      throw ApiException(
        "Impossible de contacter le serveur. Vérifiez que le backend "
        "Django est démarré et que l'adresse dans ApiConfig est correcte.",
      );
    }

    final response = await http.Response.fromStream(streamed);

    if (response.statusCode == 200) {
      return ProfileResult.fromJson(jsonDecode(response.body) as Map<String, dynamic>);
    }
    throw ApiException(_extractErrorMessage(_tryDecode(response.body)));
  }

  // Matches POST /api/profile/change-password/ — the "Sécurité & Mot de
  // passe" section. Returns nothing on success.
  static Future<void> changePassword({
    required String oldPassword,
    required String newPassword,
    required String confirmPassword,
  }) async {
    final uri = Uri.parse('${ApiConfig.baseUrl}/api/profile/change-password/');
    final headers = await _authHeaders();
    headers['Content-Type'] = 'application/json';

    http.Response response;
    try {
      response = await http
          .post(
            uri,
            headers: headers,
            body: jsonEncode({
              'old_password': oldPassword,
              'new_password': newPassword,
              'confirm_password': confirmPassword,
            }),
          )
          .timeout(const Duration(seconds: 15));
    } catch (_) {
      throw ApiException(
        "Impossible de contacter le serveur. Vérifiez que le backend "
        "Django est démarré et que l'adresse dans ApiConfig est correcte.",
      );
    }

    if (response.statusCode == 200) return;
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