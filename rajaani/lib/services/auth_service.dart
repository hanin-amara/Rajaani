import 'dart:convert';
import 'package:http/http.dart' as http;
import 'api_config.dart';

// Thrown whenever the API call fails, with a message already suitable
// to show directly to the user (in French, matching your screens).
class ApiException implements Exception {
  final String message;
  ApiException(this.message);

  @override
  String toString() => message;
}

// What a successful register/login response gives us back.
class AuthResult {
  final String fullName;
  final String email;
  final String phoneNumber;
  final String accessToken;
  final String refreshToken;

  AuthResult({
    required this.fullName,
    required this.email,
    required this.phoneNumber,
    required this.accessToken,
    required this.refreshToken,
  });

  factory AuthResult.fromJson(Map<String, dynamic> json) {
    final user = json['user'] as Map<String, dynamic>? ?? {};
    final tokens = json['tokens'] as Map<String, dynamic>? ?? {};
    return AuthResult(
      fullName: user['full_name'] as String? ?? '',
      email: user['email'] as String? ?? '',
      phoneNumber: user['phone_number'] as String? ?? '',
      accessToken: tokens['access'] as String? ?? '',
      refreshToken: tokens['refresh'] as String? ?? '',
    );
  }
}

// What register() returns now — just a confirmation, no tokens yet,
// since the account isn't active until the email is verified.
class RegisterResult {
  final String email;
  RegisterResult({required this.email});

  factory RegisterResult.fromJson(Map<String, dynamic> json) {
    return RegisterResult(email: json['email'] as String? ?? '');
  }
}

class AuthService {
  // Matches POST /api/auth/register/ on the Django backend.
  // Creates an INACTIVE account and triggers the verification email —
  // no tokens are returned here anymore, since the account isn't usable
  // until verify-signup-otp succeeds.
  static Future<RegisterResult> register({
    required String fullName,
    required String email,
    required String phoneNumber,
    required String password,
  }) async {
    final uri = Uri.parse('${ApiConfig.baseUrl}/api/auth/register/');

    http.Response response;
    try {
      response = await http
          .post(
            uri,
            headers: {'Content-Type': 'application/json'},
            body: jsonEncode({
              'full_name': fullName,
              'email': email,
              'phone_number': phoneNumber,
              'password': password,
            }),
          )
          .timeout(const Duration(seconds: 15));
    } catch (_) {
      // Covers no internet, wrong IP/port, server not running, etc.
      throw ApiException(
        "Impossible de contacter le serveur. Vérifiez que le backend "
        "Django est démarré et que l'adresse dans ApiConfig est correcte.",
      );
    }

    final Map<String, dynamic> body = _tryDecode(response.body);

    if (response.statusCode == 201) {
      return RegisterResult.fromJson(body);
    }

    throw ApiException(_extractErrorMessage(body));
  }

  // Matches POST /api/auth/verify-signup-otp/ — the "Presque fini !" screen.
  // Activates the account and returns tokens (the user is now logged in).
  static Future<AuthResult> verifySignupOtp({
    required String email,
    required String code,
  }) async {
    final uri = Uri.parse('${ApiConfig.baseUrl}/api/auth/verify-signup-otp/');

    http.Response response;
    try {
      response = await http
          .post(
            uri,
            headers: {'Content-Type': 'application/json'},
            body: jsonEncode({'email': email, 'code': code}),
          )
          .timeout(const Duration(seconds: 15));
    } catch (_) {
      throw ApiException(
        "Impossible de contacter le serveur. Vérifiez que le backend "
        "Django est démarré et que l'adresse dans ApiConfig est correcte.",
      );
    }

    final Map<String, dynamic> body = _tryDecode(response.body);

    if (response.statusCode == 200) {
      return AuthResult.fromJson(body);
    }

    throw ApiException(_extractErrorMessage(body));
  }

  // Matches POST /api/auth/resend-signup-otp/ — the "Renvoyer" link.
  // Returns nothing on success; throws ApiException (including the 30s
  // cooldown message) on failure.
  static Future<void> resendSignupOtp({required String email}) async {
    final uri = Uri.parse('${ApiConfig.baseUrl}/api/auth/resend-signup-otp/');

    http.Response response;
    try {
      response = await http
          .post(
            uri,
            headers: {'Content-Type': 'application/json'},
            body: jsonEncode({'email': email}),
          )
          .timeout(const Duration(seconds: 15));
    } catch (_) {
      throw ApiException(
        "Impossible de contacter le serveur. Vérifiez que le backend "
        "Django est démarré et que l'adresse dans ApiConfig est correcte.",
      );
    }

    if (response.statusCode == 200) return;

    final Map<String, dynamic> body = _tryDecode(response.body);
    throw ApiException(_extractErrorMessage(body));
  }

  // Matches POST /api/auth/login/ on the Django backend.
  static Future<AuthResult> login({
    required String email,
    required String password,
  }) async {
    final uri = Uri.parse('${ApiConfig.baseUrl}/api/auth/login/');

    http.Response response;
    try {
      response = await http
          .post(
            uri,
            headers: {'Content-Type': 'application/json'},
            body: jsonEncode({
              'email': email,
              'password': password,
            }),
          )
          .timeout(const Duration(seconds: 15));
    } catch (_) {
      print("LOGIN URL: ${ApiConfig.baseUrl}/api/auth/login/");
      throw ApiException(
        "Impossible de contacter le serveur. Vérifiez que le backend "
        "Django est démarré et que l'adresse dans ApiConfig est correcte.",
      );
      
    }

    final Map<String, dynamic> body = _tryDecode(response.body);

    if (response.statusCode == 200) {
      return AuthResult.fromJson(body);
    }

    // Wrong email/password comes back as {"non_field_errors": ["..."]} —
    // _extractErrorMessage already handles that shape below.
    throw ApiException(_extractErrorMessage(body));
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

  // Django REST Framework returns validation errors shaped like:
  // {"email": ["Un compte existe déjà avec cet email."]}
  // This pulls out the first message so we can show it in a SnackBar.
  static String _extractErrorMessage(Map<String, dynamic> body) {
    for (final value in body.values) {
      if (value is List && value.isNotEmpty) {
        return value.first.toString();
      }
      if (value is String) {
        return value;
      }
    }
    return "Une erreur est survenue. Veuillez réessayer.";
  }

    // Matches POST /api/auth/forgot-password/
  // Sends an OTP to the user's email.
  static Future<void> forgotPassword({
    required String email,
  }) async {
    final uri = Uri.parse('${ApiConfig.baseUrl}/api/auth/forgot-password/');

    http.Response response;
    try {
      response = await http
          .post(
            uri,
            headers: {'Content-Type': 'application/json'},
            body: jsonEncode({
              'email': email,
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

    final body = _tryDecode(response.body);
    throw ApiException(_extractErrorMessage(body));
  }

  // Matches POST /api/auth/verify-otp/
  // Verifies the OTP sent for password reset.
  static Future<void> verifyOtp({
    required String email,
    required String code,
  }) async {
    final uri = Uri.parse('${ApiConfig.baseUrl}/api/auth/verify-otp/');

    http.Response response;
    try {
      response = await http
          .post(
            uri,
            headers: {'Content-Type': 'application/json'},
            body: jsonEncode({
              'email': email,
              'code': code,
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

    final body = _tryDecode(response.body);
    throw ApiException(_extractErrorMessage(body));
  }

  // Matches POST /api/auth/reset-password/
  static Future<void> resetPassword({
  required String email,
  required String newPassword,
}) async {
  final uri = Uri.parse('${ApiConfig.baseUrl}/api/auth/reset-password/');

  http.Response response;
  try {
    response = await http
        .post(
          uri,
          headers: {'Content-Type': 'application/json'},
          body: jsonEncode({
            'email': email,
            'new_password': newPassword,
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

  final body = _tryDecode(response.body);
  throw ApiException(_extractErrorMessage(body));
}


  // Matches POST /api/auth/token/refresh/
  static Future<Map<String, String>> refreshToken({
    required String refreshToken,
  }) async {
    final uri = Uri.parse('${ApiConfig.baseUrl}/api/auth/token/refresh/');

    http.Response response;
    try {
      response = await http
          .post(
            uri,
            headers: {'Content-Type': 'application/json'},
            body: jsonEncode({
              'refresh': refreshToken,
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

    if (response.statusCode == 200) {
      return {
        'access': body['access'] ?? '',
        'refresh': body['refresh'] ?? refreshToken,
      };
    }

    throw ApiException(_extractErrorMessage(body));
  }
}