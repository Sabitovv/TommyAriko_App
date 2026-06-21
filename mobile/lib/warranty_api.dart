import 'dart:convert';
import 'dart:typed_data';

import 'package:http/http.dart' as http;
import 'package:http_parser/http_parser.dart';

import 'models.dart';

class WarrantyApi {
  WarrantyApi({this.baseUrl = 'http://localhost:8000'});

  static const requestTimeout = Duration(seconds: 12);

  final String baseUrl;
  String? authToken;

  Future<AuthSession> registerClient({
    required String fullName,
    required String email,
    required String password,
    String? city,
  }) async {
    final uri = Uri.parse('$baseUrl/api/v1/auth/register');
    final response = await http.post(
      uri,
      headers: _jsonHeaders(),
      body: jsonEncode({
        'full_name': fullName,
        'email': email,
        'city': city == null || city.trim().isEmpty ? null : city.trim(),
        'password': password,
      }),
    ).timeout(requestTimeout);

    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw Exception('Client registration failed: ${response.body}');
    }

    final session = AuthSession.fromApiJson(jsonDecode(response.body) as Map<String, dynamic>);
    authToken = session.accessToken;
    return session;
  }

  Future<AuthSession> loginClient({
    required String email,
    required String password,
  }) async {
    final uri = Uri.parse('$baseUrl/api/v1/auth/login');
    final response = await http.post(
      uri,
      headers: _jsonHeaders(),
      body: jsonEncode({'email': email, 'password': password}),
    ).timeout(requestTimeout);

    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw Exception('Client login failed: ${response.body}');
    }

    final session = AuthSession.fromApiJson(jsonDecode(response.body) as Map<String, dynamic>);
    authToken = session.accessToken;
    return session;
  }

  Future<AuthSession> googleAuth({String? idToken, String? accessToken, String? email, String? fullName}) async {
    final resp = await http.post(
      Uri.parse('$baseUrl/api/v1/auth/google'),
      headers: {'Content-Type': 'application/json'},
      body: jsonEncode({
        if (idToken != null) 'id_token': idToken,
        if (accessToken != null) 'access_token': accessToken,
        if (email != null) 'email': email,
        if (fullName != null) 'full_name': fullName,
      }),
    ).timeout(const Duration(seconds: 12));
    if (resp.statusCode != 200) {
      throw Exception('Google auth failed: ${resp.body}');
    }
    final session = AuthSession.fromApiJson(jsonDecode(resp.body) as Map<String, dynamic>);
    authToken = session.accessToken;
    return session;
  }

  Future<AuthSession> appleAuth(String identityToken) async {
    final resp = await http.post(
      Uri.parse('$baseUrl/api/v1/auth/apple'),
      headers: {'Content-Type': 'application/json'},
      body: jsonEncode({'identity_token': identityToken}),
    ).timeout(const Duration(seconds: 12));
    if (resp.statusCode != 200) {
      throw Exception('Apple auth failed: ${resp.body}');
    }
    final session = AuthSession.fromApiJson(jsonDecode(resp.body) as Map<String, dynamic>);
    authToken = session.accessToken;
    return session;
  }

  Future<UserAccount> getMe() async {
    final uri = Uri.parse('$baseUrl/api/v1/auth/me');
    final response = await http.get(uri, headers: _authHeaders()).timeout(requestTimeout);

    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw Exception('Current user failed: ${response.body}');
    }

    return UserAccount.fromApiJson(jsonDecode(response.body) as Map<String, dynamic>);
  }

  Future<bool> checkEmailExists(String email) async {
    final resp = await http.get(
      Uri.parse('$baseUrl/api/v1/auth/check-email?email=${Uri.encodeComponent(email)}'),
      headers: _jsonHeaders(),
    ).timeout(requestTimeout);
    if (resp.statusCode != 200) return false;
    final data = jsonDecode(resp.body) as Map<String, dynamic>;
    return data['exists'] == true;
  }

  Future<EmailVerificationStartResult> sendEmailVerificationCode(String email) async {
    final uri = Uri.parse('$baseUrl/api/v1/email-verifications');
    final response = await http.post(
      uri,
      headers: _jsonHeaders(),
      body: jsonEncode({'email': email}),
    ).timeout(requestTimeout);

    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw Exception('Email verification start failed: ${response.body}');
    }

    final data = jsonDecode(response.body) as Map<String, dynamic>;
    return EmailVerificationStartResult(
      id: data['id'] as String,
      email: data['email'] as String,
      devCode: data['dev_code'] as String,
    );
  }

  Future<bool> confirmEmailVerification({
    required String id,
    required String email,
    required String code,
  }) async {
    final uri = Uri.parse('$baseUrl/api/v1/email-verifications/confirm');
    final response = await http.post(
      uri,
      headers: _jsonHeaders(),
      body: jsonEncode({'id': id, 'email': email, 'code': code}),
    ).timeout(requestTimeout);

    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw Exception('Email verification confirm failed: ${response.body}');
    }

    final data = jsonDecode(response.body) as Map<String, dynamic>;
    return data['verified'] as bool? ?? false;
  }

  Future<AuthSession> authEmailCode({
    required String verificationId,
    required String email,
    required String code,
    String? fullName,
  }) async {
    final resp = await http.post(
      Uri.parse('$baseUrl/api/v1/auth/email-code'),
      headers: _jsonHeaders(),
      body: jsonEncode({
        'verification_id': verificationId,
        'email': email,
        'code': code,
        if (fullName != null) 'full_name': fullName,
      }),
    ).timeout(requestTimeout);
    if (resp.statusCode != 200) {
      final body = jsonDecode(resp.body) as Map<String, dynamic>;
      throw Exception(body['detail'] as String? ?? 'Email code auth failed');
    }
    final session = AuthSession.fromApiJson(jsonDecode(resp.body) as Map<String, dynamic>);
    authToken = session.accessToken;
    return session;
  }

  Future<void> resetPassword({
    required String verificationId,
    required String email,
    required String code,
    required String newPassword,
  }) async {
    final resp = await http.post(
      Uri.parse('$baseUrl/api/v1/auth/reset-password'),
      headers: _jsonHeaders(),
      body: jsonEncode({
        'verification_id': verificationId,
        'email': email,
        'code': code,
        'new_password': newPassword,
      }),
    ).timeout(requestTimeout);
    if (resp.statusCode != 200) {
      final body = jsonDecode(resp.body) as Map<String, dynamic>;
      throw Exception(body['detail'] as String? ?? 'Reset password failed');
    }
  }

  Future<UploadResult> uploadImage({
    required String filename,
    required Uint8List bytes,
    String contentType = 'image/jpeg',
  }) async {
    final uri = Uri.parse('$baseUrl/api/v1/uploads');
    final request = http.MultipartRequest('POST', uri)
      ..headers.addAll(_authOnlyHeaders())
      ..files.add(
        http.MultipartFile.fromBytes(
          'file',
          bytes,
          filename: filename,
          contentType: _mediaType(contentType),
        ),
      );

    final streamed = await request.send().timeout(requestTimeout);
    final response = await http.Response.fromStream(streamed).timeout(requestTimeout);

    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw Exception('Image upload failed: ${response.body}');
    }

    return UploadResult.fromApiJson(jsonDecode(response.body) as Map<String, dynamic>);
  }

  Future<WarrantyItem> registerWarranty(WarrantyDraft draft) async {
    final uri = Uri.parse('$baseUrl/api/v1/warranties');
    final response = await http.post(
      uri,
      headers: _authJsonHeaders(),
      body: jsonEncode(draft.toApiJson()),
    ).timeout(requestTimeout);

    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw Exception('Warranty registration failed: ${response.body}');
    }

    return WarrantyItem.fromApiJson(jsonDecode(response.body) as Map<String, dynamic>);
  }

  Future<List<WarrantyItem>> getMyWarranties() async {
    final uri = Uri.parse('$baseUrl/api/v1/me/warranties');
    final response = await http.get(uri, headers: _authHeaders()).timeout(requestTimeout);

    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw Exception('Warranty list failed: ${response.body}');
    }

    final data = jsonDecode(response.body) as List<dynamic>;
    return data.whereType<Map<String, dynamic>>().map(WarrantyItem.fromApiJson).toList();
  }

  String fileDownloadUrl(String fileId) {
    final token = authToken;
    if (token == null || token.isEmpty) {
      return '$baseUrl/api/v1/files/$fileId';
    }
    return '$baseUrl/api/v1/files/$fileId?access_token=${Uri.encodeComponent(token)}';
  }

  Future<String> createAudienceLead(AudienceLeadDraft draft) async {
    final uri = Uri.parse('$baseUrl/api/v1/audience/leads');
    final response = await http.post(
      uri,
      headers: _jsonHeaders(),
      body: jsonEncode(draft.toApiJson()),
    ).timeout(requestTimeout);

    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw Exception('Audience lead failed: ${response.body}');
    }

    final data = jsonDecode(response.body) as Map<String, dynamic>;
    return data['id'] as String;
  }

  Future<List<String>> getWbCategories() async {
    final resp = await http.get(
      Uri.parse('$baseUrl/api/v1/wb/categories'),
      headers: _jsonHeaders(),
    ).timeout(const Duration(seconds: 30));
    if (resp.statusCode != 200) throw Exception('Failed to load WB categories');
    return (jsonDecode(resp.body) as List<dynamic>).cast<String>();
  }

  Map<String, String> _jsonHeaders() => {'Content-Type': 'application/json'};

  Map<String, String> _authJsonHeaders() => {
        ..._jsonHeaders(),
        ..._authOnlyHeaders(),
      };

  Map<String, String> _authHeaders() => _authOnlyHeaders();

  Map<String, String> _authOnlyHeaders() {
    final token = authToken;
    if (token == null || token.isEmpty) {
      throw StateError('Auth token is missing');
    }
    return {'Authorization': 'Bearer $token'};
  }

  MediaType _mediaType(String contentType) {
    final parts = contentType.split('/');
    if (parts.length != 2) {
      return MediaType('image', 'jpeg');
    }
    return MediaType(parts.first, parts.last);
  }
}

class EmailVerificationStartResult {
  const EmailVerificationStartResult({
    required this.id,
    required this.email,
    required this.devCode,
  });

  final String id;
  final String email;
  final String devCode;
}
