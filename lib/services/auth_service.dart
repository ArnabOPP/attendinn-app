import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

class UserProfile {
  final String sub;
  final String email;
  final String name;
  final List<dynamic> roles;

  UserProfile({required this.sub, required this.email, required this.name, this.roles = const []});

  factory UserProfile.fromJson(Map<String, dynamic> json) {
    return UserProfile(
      sub: json['sub'] ?? '',
      email: json['email'] ?? '',
      name: json['name'] ?? '',
      roles: json['https://attendinn.com/roles'] ?? [],
    );
  }

  bool get isTeacher => roles.contains('teacher') || roles.contains('Teacher');
}

class AuthService extends ChangeNotifier {
  final String auth0Domain = 'arnabchatterjee.us.auth0.com';
  final String clientId = 'Lm4GnJswoDeBAdB3lE7topDfdB2m2IgU';

  final String backendUrl = 'https://attendinn-backend.vercel.app/api';

  bool _isLoading = false;
  bool get isLoading => _isLoading;

  String? _accessToken;
  UserProfile? _userProfile;
  Map<String, dynamic>? _backendUser;

  UserProfile? get userProfile => _userProfile;
  Map<String, dynamic>? get backendUser => _backendUser;
  bool get isAuthenticated => _accessToken != null;

  Map<String, dynamic> _parseJwt(String token) {
    final parts = token.split('.');
    if (parts.length != 3) throw Exception('Invalid token');

    final payload = parts[1];
    var normalized = base64Url.normalize(payload);
    var resp = utf8.decode(base64Url.decode(normalized));
    return json.decode(resp);
  }

  Future<void> checkPersistentLogin() async {
    if (_accessToken != null) return;

    final prefs = await SharedPreferences.getInstance();
    final savedAccessToken = prefs.getString('access_token');
    final savedIdToken = prefs.getString('id_token');

    if (savedAccessToken != null && savedIdToken != null) {
      try {
        _accessToken = savedAccessToken;
        final jwtPayload = _parseJwt(savedIdToken);
        _userProfile = UserProfile.fromJson(jwtPayload);

        await fetchBackendUser();
        notifyListeners();
      } catch (e) {
        debugPrint("Persistent session restoration failed: $e");
        _accessToken = null;
        _userProfile = null;
        _backendUser = null;
        notifyListeners();
      }
    }
  }

  Future<void> loginWithPassword(String email, String password) async {
    _isLoading = true;
    notifyListeners();

    try {
      final response = await http.post(
        Uri.parse('https://$auth0Domain/oauth/token'),
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode({
          'grant_type': 'password',
          'username': email,
          'password': password,
          'client_id': clientId,
          'scope': 'openid profile email',
        }),
      );

      if (response.statusCode != 200) {
        throw Exception(jsonDecode(response.body)['error_description'] ?? 'Auth0 Login Failed');
      }

      final data = jsonDecode(response.body);
      _accessToken = data['access_token'];
      final idToken = data['id_token'];

      if (idToken == null) throw Exception('Missing ID Token from Auth0.');

      final jwtPayload = _parseJwt(idToken);
      _userProfile = UserProfile.fromJson(jwtPayload);

      await _syncUserToBackend(
        auth0Id: _userProfile!.sub,
        email: _userProfile!.email,
        name: _userProfile!.name,
        isTeacher: _userProfile!.isTeacher,
      );

      final prefs = await SharedPreferences.getInstance();
      await prefs.setString('access_token', _accessToken!);
      await prefs.setString('id_token', idToken);
    } catch (e) {
      _isLoading = false;
      notifyListeners();
      rethrow;
    }

    _isLoading = false;
    notifyListeners();
  }

  Future<void> _syncUserToBackend({required String auth0Id, required String email, required String name, required bool isTeacher}) async {
    final role = isTeacher ? 'teacher' : 'student';

    final response = await http.post(
      Uri.parse('$backendUrl/users/register'),
      headers: {'Content-Type': 'application/json'},
      body: jsonEncode({
        'auth0Id': auth0Id,
        'email': email,
        'name': name,
        'role': role,
        'deviceId': 'device_info_placeholder'
      }),
    );

    if (response.statusCode == 200) {
      _backendUser = jsonDecode(response.body);
    } else {
      print('Warning: Failed to sync user to MongoDB backend. Code: ${response.statusCode}');
    }
  }

  Future<void> fetchBackendUser() async {
    if (_userProfile == null) return;
    try {
      final response = await http.get(Uri.parse('$backendUrl/users/${_userProfile!.sub}'));
      if (response.statusCode == 200) {
        _backendUser = jsonDecode(response.body);
        notifyListeners();
      } else {
        print('Warning: Failed to fetch backend user. Code: ${response.statusCode}');
      }
    } catch (e) {
      print('Warning: Failed to fetch backend user: $e');
    }
  }

  Future<void> logout() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove('access_token');
    await prefs.remove('id_token');
    _accessToken = null;
    _userProfile = null;
    _backendUser = null;
    notifyListeners();
  }
}
