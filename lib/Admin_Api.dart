import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import 'api_config.dart';
import 'dart:async';

class AdminApi {
  static const _tokenKey = 'admin_access_token';
  static const _refreshKey = 'admin_refresh_token';

  String? _accessToken;
  String? _pendingChallengeToken;

  Future<String?> restoreToken() async {
    final prefs = await SharedPreferences.getInstance();
    _accessToken = prefs.getString(_tokenKey);
    return _accessToken;
  }

  Future<void> _saveTokens(String access, String refresh) async {
    _accessToken = access;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_tokenKey, access);
    await prefs.setString(_refreshKey, refresh);
  }

  Future<void> logout() async {
    _accessToken = null;
    _pendingChallengeToken = null;
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_tokenKey);
    await prefs.remove(_refreshKey);
  }

  Future<void> setUserSuspended(String userId, bool isSuspended) async {
    await _request(
      'PATCH',
      '/admin/users/$userId/suspend',
      body: {'isSuspended': isSuspended},
    );
  }


  Future<dynamic> _request(
    String method,
    String path, {
    Map<String, dynamic>? body,
    bool auth = true,
  }) async {
    final uri = Uri.parse('${ApiConfig.baseUrl}$path');
    final headers = <String, String>{
      'Content-Type': 'application/json',
      'Accept': 'application/json',
      if (auth && _accessToken != null) 'Authorization': 'Bearer $_accessToken',
    };

    final encoded = body != null ? jsonEncode(body) : null;
        late http.Response res;
    try {
      switch (method) {
        case 'GET':
          res = await http
              .get(uri, headers: headers)
              .timeout(const Duration(seconds: 60));
          break;
        case 'POST':
          res = await http
              .post(uri, headers: headers, body: encoded)
              .timeout(const Duration(seconds: 60));
          break;
        case 'PATCH':
          res = await http
              .patch(uri, headers: headers, body: encoded)
              .timeout(const Duration(seconds: 60));
          break;
        case 'DELETE':
          res = await http
              .delete(uri, headers: headers)
              .timeout(const Duration(seconds: 60));
          break;
        default:
          throw UnsupportedError('Unsupported method: $method');
      }
    } on TimeoutException {
      throw Exception(
        'Server took too long to respond (it may be waking up). Please try again.',
      );
    } on http.ClientException {
      throw Exception(
        'Unable to connect to the server. Please check your internet connection.',
      );
    } catch (_) {
      throw Exception(
        'Network error. Please check your internet connection and try again.',
      );
    }

    if (res.body.trim().isEmpty) {
      if (res.statusCode >= 200 && res.statusCode < 300) return null;
      throw Exception('Request failed (${res.statusCode})');
    }

    final decoded = jsonDecode(res.body);
    if (res.statusCode >= 200 && res.statusCode < 300) return decoded;

    final msg = decoded is Map && decoded['message'] != null
        ? (decoded['message'] is List
            ? (decoded['message'] as List).first.toString()
            : decoded['message'].toString())
        : 'Request failed (${res.statusCode})';
    throw Exception(msg);
  }

  Future<void> beginLogin(String phone, String password) async {
    final data = await _request(
      'POST',
      '/auth/login',
      auth: false,
      body: {'phone': phone.trim(), 'password': password},
    ) as Map<String, dynamic>;
    _pendingChallengeToken = data['challengeToken'] as String?;
    if (_pendingChallengeToken == null || _pendingChallengeToken!.isEmpty) {
      throw Exception('No OTP challenge token returned.');
    }
  }

  Future<Map<String, dynamic>> verifyOtp(String otp) async {
    if (_pendingChallengeToken == null) {
      throw Exception('Enter phone and password first.');
    }
    final data = await _request(
      'POST',
      '/auth/verify-otp',
      auth: false,
      body: {'challengeToken': _pendingChallengeToken, 'otp': otp.trim()},
    ) as Map<String, dynamic>;

    final user = data['user'] as Map<String, dynamic>;
    if (user['role'] != 'admin') {
      throw Exception('This account does not have admin access.');
    }

    await _saveTokens(
      data['accessToken'] as String,
      data['refreshToken'] as String,
    );
    _pendingChallengeToken = null;
    return user;
  }
    Future<void> requestPasswordReset(String email) async {
    await _request(
      'POST',
      '/auth/forgot-password',
      auth: false,
      body: {'email': email.trim()},
    );
  }

  Future<void> resetPassword({
    required String email,
    required String code,
    required String newPassword,
  }) async {
    await _request(
      'POST',
      '/auth/reset-password',
      auth: false,
      body: {
        'email': email.trim(),
        'code': code.trim(),
        'newPassword': newPassword,
      },
    );
  }

  Future<Map<String, dynamic>> getMe() async {
    return await _request('GET', '/users/me') as Map<String, dynamic>;
  }

  Future<Map<String, dynamic>> getStats() async {
    return await _request('GET', '/admin/stats') as Map<String, dynamic>;
  }

  Future<List<dynamic>> getUsers({String search = ''}) async {
    final q = search.trim().isEmpty
        ? ''
        : '?search=${Uri.encodeQueryComponent(search.trim())}';
    return await _request('GET', '/admin/users$q') as List<dynamic>;
  }

  Future<void> setUserVerified(String userId, bool isVerified) async {
    await _request(
      'PATCH',
      '/admin/users/$userId/verify',
      body: {'isVerified': isVerified},
    );
  }

  Future<List<dynamic>> getRequests() async {
    return await _request('GET', '/admin/requests') as List<dynamic>;
  }

  Future<List<dynamic>> getBookings() async {
    return await _request('GET', '/admin/bookings') as List<dynamic>;
  }

    Future<List<dynamic>> getPayments() async {
    return await _request('GET', '/payments/admin/all') as List<dynamic>;
  }


  Future<List<dynamic>> getCategories() async {
    return await _request('GET', '/categories', auth: false) as List<dynamic>;
  }

  Future<void> createCategory(Map<String, dynamic> body) async {
    await _request('POST', '/admin/categories', body: body);
  }

  Future<void> updateCategory(String id, Map<String, dynamic> body) async {
    await _request('PATCH', '/admin/categories/$id', body: body);
  }

  Future<void> deleteCategory(String id) async {
    await _request('DELETE', '/admin/categories/$id');
  }
}