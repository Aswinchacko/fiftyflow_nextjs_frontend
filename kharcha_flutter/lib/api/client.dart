import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';

// Next.js backend. For Android emulator use http://10.0.2.2:3000
const String _baseUrl = 'http://localhost:3000';
const _tokenKey = 'expense_tracker_access_token';
const _refreshKey = 'expense_tracker_refresh_token';

final _secureStorage = const FlutterSecureStorage(aOptions: AndroidOptions(encryptedSharedPreferences: true));

class ApiClient {
  static Future<String?> _getToken() async {
    var v = await _secureStorage.read(key: _tokenKey);
    if (v == null) v = await _migrateFromPrefs(_tokenKey);
    return v;
  }

  static Future<String?> _getRefreshToken() async {
    var v = await _secureStorage.read(key: _refreshKey);
    if (v == null) v = await _migrateFromPrefs(_refreshKey);
    return v;
  }

  static Future<String?> _migrateFromPrefs(String key) async {
    final prefs = await SharedPreferences.getInstance();
    final v = prefs.getString(key);
    if (v != null) {
      await _secureStorage.write(key: key, value: v);
      await prefs.remove(key);
    }
    return v;
  }

  static Future<void> _setTokens(String? access, String? refresh) async {
    if (access != null) await _secureStorage.write(key: _tokenKey, value: access);
    if (refresh != null) await _secureStorage.write(key: _refreshKey, value: refresh);
  }

  static Future<void> clearTokens() async {
    await _secureStorage.delete(key: _tokenKey);
    await _secureStorage.delete(key: _refreshKey);
  }

  static Future<String?> _refresh() async {
    final refresh = await _getRefreshToken();
    if (refresh == null) return null;
    final res = await http.post(
      Uri.parse('$_baseUrl/api/auth/refresh'),
      headers: {'Content-Type': 'application/json'},
      body: jsonEncode({'refreshToken': refresh}),
    );
    if (res.statusCode != 200) {
      await clearTokens();
      return null;
    }
    final data = jsonDecode(res.body);
    final access = data['accessToken'] as String?;
    if (access != null) await _setTokens(access, refresh);
    return access;
  }

  static Future<http.Response> _request(String method, String path, {Map<String, dynamic>? body}) async {
    var token = await _getToken();
    var uri = Uri.parse('$_baseUrl$path');

    Future<http.Response> doReq(String? t) async {
      final headers = {'Content-Type': 'application/json', if (t != null) 'Authorization': 'Bearer $t'};
      switch (method) {
        case 'GET': return await http.get(uri, headers: headers);
        case 'POST': return await http.post(uri, headers: headers, body: body != null ? jsonEncode(body) : null);
        case 'PUT': return await http.put(uri, headers: headers, body: body != null ? jsonEncode(body) : null);
        case 'PATCH': return await http.patch(uri, headers: headers, body: body != null ? jsonEncode(body) : null);
        case 'DELETE': return await http.delete(uri, headers: headers);
        default: return await http.get(uri, headers: headers);
      }
    }

    var res = await doReq(token);
    if (res.statusCode == 401 && token != null) {
      token = await _refresh();
      res = await doReq(token);
    }
    return res;
  }

  static Future<http.Response> _put(String path, Map<String, dynamic> body) async {
    var token = await _getToken();
    var uri = Uri.parse('$_baseUrl$path');
    var res = await http.put(uri, headers: {'Content-Type': 'application/json', if (token != null) 'Authorization': 'Bearer $token'}, body: jsonEncode(body));
    if (res.statusCode == 401 && token != null) {
      token = await _refresh();
      res = await http.put(uri, headers: {'Content-Type': 'application/json', if (token != null) 'Authorization': 'Bearer $token'}, body: jsonEncode(body));
    }
    return res;
  }

  static Future<http.Response> _patch(String path, Map<String, dynamic> body) async {
    var token = await _getToken();
    var uri = Uri.parse('$_baseUrl$path');
    var res = await http.patch(uri, headers: {'Content-Type': 'application/json', if (token != null) 'Authorization': 'Bearer $token'}, body: jsonEncode(body));
    if (res.statusCode == 401 && token != null) {
      token = await _refresh();
      res = await http.patch(uri, headers: {'Content-Type': 'application/json', if (token != null) 'Authorization': 'Bearer $token'}, body: jsonEncode(body));
    }
    return res;
  }

  static Future<http.Response> _delete(String path) async {
    var token = await _getToken();
    var uri = Uri.parse('$_baseUrl$path');
    var res = await http.delete(uri, headers: {if (token != null) 'Authorization': 'Bearer $token'});
    if (res.statusCode == 401 && token != null) {
      token = await _refresh();
      res = await http.delete(uri, headers: {if (token != null) 'Authorization': 'Bearer $token'});
    }
    return res;
  }

  // Auth
  static Future<Map<String, dynamic>> register(String name, String email, String password) async {
    final res = await http.post(
      Uri.parse('$_baseUrl/api/auth/register'),
      headers: {'Content-Type': 'application/json'},
      body: jsonEncode({'name': name, 'email': email, 'password': password}),
    );
    final data = jsonDecode(res.body);
    if (res.statusCode != 200 && res.statusCode != 201) throw Exception(data['error'] ?? 'Registration failed');
    await _setTokens(data['accessToken'], data['refreshToken']);
    return data;
  }

  static Future<Map<String, dynamic>> login(String email, String password) async {
    final res = await http.post(
      Uri.parse('$_baseUrl/api/auth/login'),
      headers: {'Content-Type': 'application/json'},
      body: jsonEncode({'email': email, 'password': password}),
    );
    final data = jsonDecode(res.body);
    if (res.statusCode != 200) throw Exception(data['error'] ?? 'Invalid credentials');
    await _setTokens(data['accessToken'], data['refreshToken']);
    return data;
  }

  static Future<void> logout() async {
    final token = await _getToken();
    if (token != null) {
      try {
        await http.post(Uri.parse('$_baseUrl/api/auth/logout'), headers: {'Authorization': 'Bearer $token'});
      } catch (_) {}
    }
    await clearTokens();
  }

  static Future<Map<String, dynamic>?> getMe() async {
    final res = await _request('GET', '/api/auth/me');
    if (res.statusCode != 200) return null;
    return jsonDecode(res.body);
  }

  static Future<Map<String, dynamic>?> putProfile(Map<String, dynamic> body) async {
    final res = await _patch('/api/auth/me', body);
    if (res.statusCode != 200) return null;
    return jsonDecode(res.body);
  }

  // Transactions
  static Future<List<dynamic>> getTransactions([String? search]) async {
    final path = search != null && search.isNotEmpty ? '/api/transactions?search=${Uri.encodeComponent(search)}' : '/api/transactions';
    final res = await _request('GET', path);
    if (res.statusCode != 200) throw Exception('Failed to load transactions');
    final data = jsonDecode(res.body);
    return (data['transactions'] as List?) ?? [];
  }

  static Future<Map<String, dynamic>> addTransaction(Map<String, dynamic> body) async {
    final res = await _request('POST', '/api/transactions', body: body);
    if (res.statusCode != 200 && res.statusCode != 201) {
      final d = jsonDecode(res.body);
      throw Exception(d['error'] ?? 'Failed to add');
    }
    return jsonDecode(res.body)['transaction'];
  }

  static Future<Map<String, dynamic>> updateTransaction(String id, Map<String, dynamic> body) async {
    final token = await _getToken();
    var uri = Uri.parse('$_baseUrl/api/transactions/$id');
    var res = await http.put(uri, headers: {'Content-Type': 'application/json', if (token != null) 'Authorization': 'Bearer $token'}, body: jsonEncode(body));
    if (res.statusCode == 401 && token != null) {
      final t = await _refresh();
      res = await http.put(uri, headers: {'Content-Type': 'application/json', if (t != null) 'Authorization': 'Bearer $t'}, body: jsonEncode(body));
    }
    if (res.statusCode != 200) throw Exception('Failed to update');
    return jsonDecode(res.body)['transaction'];
  }

  static Future<void> deleteTransaction(String id) async {
    final res = await _delete('/api/transactions/$id');
    if (res.statusCode != 200 && res.statusCode != 204) throw Exception('Failed to delete');
  }

  // Budget
  static Future<Map<String, dynamic>?> getBudget() async {
    final res = await _request('GET', '/api/budget');
    if (res.statusCode != 200) return null;
    return jsonDecode(res.body);
  }

  static Future<Map<String, dynamic>> putBudget(Map<String, dynamic> body) async {
    final res = await _put('/api/budget', body);
    if (res.statusCode != 200) throw Exception('Failed to save budget');
    return jsonDecode(res.body);
  }
}
