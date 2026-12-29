import 'api_service.dart';
import 'api_config.dart';
import 'auth_service.dart';

class UserService {
  final ApiService _apiService;
  final AuthService _authService;

  UserService({ApiService? apiService, AuthService? authService})
      : _apiService = apiService ?? ApiService(),
        _authService = authService ?? AuthService();

  // Public registration endpoint (parent role)
  Future<Map<String, dynamic>> createUser({
    required String username,
    required String email,
    required String password,
    String? fullName,
    String role = 'parent',
  }) async {
    return await _apiService.post(
      ApiConfig.usersEndpoint,
      body: {
        'username': username,
        'email': email,
        'password': password,
        'full_name': fullName,
        'role': role,
      },
      requireAuth: false,
    );
  }

  // Admin-only user creation (teacher, student, parent, admin)
  Future<Map<String, dynamic>> adminCreateUser({
    required String username,
    required String email,
    required String password,
    String? fullName,
    required String role,
  }) async {
    return await _apiService.post(
      '${ApiConfig.usersEndpoint}/admin-create',
      body: {
        'username': username,
        'email': email,
        'password': password,
        'full_name': fullName,
        'role': role,
      },
    );
  }

  Future<List<Map<String, dynamic>>> getUsers({int skip = 0, int limit = 100}) async {
    final response =
        await _apiService.get('${ApiConfig.usersEndpoint}?skip=$skip&limit=$limit');
    return (response as List?)?.cast<Map<String, dynamic>>() ?? [];
  }

  Future<Map<String, dynamic>> getUserById(int userId) async {
    return await _apiService.get('${ApiConfig.usersEndpoint}/$userId');
  }

  Future<Map<String, dynamic>> updateUser(
    int userId, {
    String? email,
    String? fullName,
    String? password,
    String? role,
  }) async {
    final body = <String, dynamic>{};
    if (email != null) body['email'] = email;
    if (fullName != null) body['full_name'] = fullName;
    if (password != null) body['password'] = password;
    if (role != null) body['role'] = role;

    return await _apiService.put(
      '${ApiConfig.usersEndpoint}/$userId',
      body: body,
    );
  }

  Future<void> deleteUser(int userId) async {
    await _apiService.delete('${ApiConfig.usersEndpoint}/$userId');
  }

  /// Sync current Firebase Auth user with FastAPI & Firestore `/users/{uid}`.
  Future<Map<String, dynamic>> syncFirebaseSession({
    String? fallbackDisplayName,
    String requestedRole = 'parent',
  }) async {
    final fbUser = _authService.currentFirebaseUser;
    if (fbUser == null) {
      throw Exception('No active Firebase user found.');
    }

    final firestoreRole = await _authService.syncFirestoreUserProfile(
      fbUser,
      fallbackDisplayName: fallbackDisplayName,
      requestedRole: requestedRole,
    );
    final idToken = await _authService.getToken(forceRefresh: true);
    if (idToken == null || idToken.isEmpty) {
      throw Exception('Could not retrieve Firebase ID token.');
    }

    final response = await _apiService.post(
      ApiConfig.authFirebaseEndpoint,
      body: {'requested_role': requestedRole},
    ) as Map<String, dynamic>;
    final user = Map<String, dynamic>.from(response['user'] as Map);

    final effectiveRole =
        (firestoreRole ?? user['role']?.toString() ?? 'parent').toLowerCase();

    await _authService.saveAuthData(
      token: idToken,
      userId: user['id'] as int,
      username: user['username'] as String,
      role: effectiveRole,
      firebaseUid: fbUser.uid,
    );

    user['effective_role'] = effectiveRole;
    return user;
  }

  // Legacy OAuth2 password login (useful for local seeded accounts without Firebase)
  Future<Map<String, dynamic>> login({
    required String username,
    required String password,
  }) async {
    final response = await _apiService.postForm(
      ApiConfig.authLoginEndpoint,
      fields: {
        'username': username,
        'password': password,
      },
    );

    if (response.containsKey('access_token') && response.containsKey('user')) {
      final user = response['user'] as Map<String, dynamic>;
      await _authService.saveAuthData(
        token: response['access_token'] as String,
        userId: user['id'] as int,
        username: user['username'] as String,
        role: user['role'] as String,
      );
    }

    return response;
  }

  Future<void> logout() async {
    await _authService.signOut();
  }

  Future<bool> isLoggedIn() async {
    return await _authService.isAuthenticated();
  }
}
