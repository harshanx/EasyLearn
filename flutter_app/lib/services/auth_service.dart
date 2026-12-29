import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart' as fb_auth;
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:google_sign_in/google_sign_in.dart';
import 'package:shared_preferences/shared_preferences.dart';

class AuthService {
  static const String _tokenKey = 'auth_token';
  static const String _userIdKey = 'user_id';
  static const String _usernameKey = 'username';
  static const String _userRoleKey = 'user_role';
  static const String _firebaseUidKey = 'firebase_uid';

  // Web OAuth Client ID (client_type: 3) from google-services.json for Android idToken issuance
  static const String _googleServerClientId =
      '640941249113-h372rln44t8g5suuja244phfdjeg70am.apps.googleusercontent.com';

  static bool _googleInitialized = false;

  bool get isFirebaseReady => Firebase.apps.isNotEmpty;

  fb_auth.FirebaseAuth? get _firebaseAuth =>
      isFirebaseReady ? fb_auth.FirebaseAuth.instance : null;

  FirebaseFirestore? get _firestore =>
      isFirebaseReady ? FirebaseFirestore.instance : null;

  fb_auth.User? get currentFirebaseUser => _firebaseAuth?.currentUser;

  Future<void> _ensureGoogleInitialized() async {
    if (kIsWeb || _googleInitialized) return;
    await GoogleSignIn.instance.initialize(
      serverClientId: _googleServerClientId,
    );
    _googleInitialized = true;
  }

  // Save authentication data locally
  Future<void> saveAuthData({
    required String token,
    required int userId,
    required String username,
    required String role,
    String? firebaseUid,
  }) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_tokenKey, token);
    await prefs.setInt(_userIdKey, userId);
    await prefs.setString(_usernameKey, username);
    await prefs.setString(_userRoleKey, role);
    if (firebaseUid != null && firebaseUid.isNotEmpty) {
      await prefs.setString(_firebaseUidKey, firebaseUid);
    }
  }

  // Get live Firebase ID token when signed in via Firebase, or cached fallback token
  Future<String?> getToken({bool forceRefresh = false}) async {
    final fbUser = _firebaseAuth?.currentUser;
    if (fbUser != null) {
      try {
        final idToken = await fbUser.getIdToken(forceRefresh);
        if (idToken != null && idToken.isNotEmpty) {
          final prefs = await SharedPreferences.getInstance();
          await prefs.setString(_tokenKey, idToken);
          return idToken;
        }
      } catch (_) {}
    }
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString(_tokenKey);
  }

  Future<int?> getUserId() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getInt(_userIdKey);
  }

  Future<String?> getUsername() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString(_usernameKey);
  }

  Future<String?> getUserRole() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString(_userRoleKey);
  }

  Future<String?> getFirebaseUid() async {
    final fbUser = _firebaseAuth?.currentUser;
    if (fbUser != null) return fbUser.uid;
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString(_firebaseUidKey);
  }

  Future<bool> isAuthenticated() async {
    final token = await getToken();
    return token != null && token.isNotEmpty;
  }

  Future<fb_auth.UserCredential> signInWithEmail({
    required String email,
    required String password,
  }) async {
    final auth = _firebaseAuth;
    if (auth == null) {
      throw Exception('Firebase is not initialized on this device.');
    }
    return await auth.signInWithEmailAndPassword(
      email: email.trim(),
      password: password,
    );
  }

  Future<fb_auth.UserCredential> registerWithEmail({
    required String email,
    required String password,
    String? displayName,
  }) async {
    final auth = _firebaseAuth;
    if (auth == null) {
      throw Exception('Firebase is not initialized on this device.');
    }
    final credential = await auth.createUserWithEmailAndPassword(
      email: email.trim(),
      password: password,
    );
    if (displayName != null &&
        displayName.trim().isNotEmpty &&
        credential.user != null) {
      await credential.user!.updateDisplayName(displayName.trim());
    }
    return credential;
  }

  Future<fb_auth.UserCredential> signInWithGoogle() async {
    final auth = _firebaseAuth;
    if (auth == null) {
      throw Exception('Firebase is not initialized on this device.');
    }
    if (kIsWeb) {
      return await auth.signInWithPopup(fb_auth.GoogleAuthProvider());
    }

    await _ensureGoogleInitialized();
    final googleUser = await GoogleSignIn.instance.authenticate();
    final googleAuth = googleUser.authentication;
    if (googleAuth.idToken == null) {
      throw Exception('Google Sign-In did not return an ID token.');
    }

    final credential = fb_auth.GoogleAuthProvider.credential(
      idToken: googleAuth.idToken,
    );
    return await auth.signInWithCredential(credential);
  }

  Future<void> sendPasswordResetEmail(String email) async {
    final auth = _firebaseAuth;
    if (auth == null) {
      throw Exception('Firebase is not initialized on this device.');
    }
    await auth.sendPasswordResetEmail(email: email.trim());
  }

  /// Ensures `/users/{uid}` exists in Cloud Firestore (defaulting new users to `parent`)
  /// and returns the stored role if Firestore is enabled and reachable.
  Future<String?> syncFirestoreUserProfile(
    fb_auth.User fbUser, {
    String? fallbackDisplayName,
    String requestedRole = 'parent',
  }) async {
    final db = _firestore;
    if (db == null) return null;

    try {
      final docRef = db.collection('users').doc(fbUser.uid);
      final snap = await docRef.get();
      if (snap.exists) {
        final data = snap.data();
        final role = data?['role']?.toString().trim().toLowerCase();
        return (role != null && role.isNotEmpty) ? role : 'parent';
      }

      final rawDisplayName = (fbUser.displayName?.trim().isNotEmpty ?? false)
          ? fbUser.displayName!.trim()
          : (fallbackDisplayName?.trim().isNotEmpty ?? false)
              ? fallbackDisplayName!.trim()
              : (fbUser.email?.split('@').first ?? 'Parent User');
      final displayName = rawDisplayName.length > 100
          ? rawDisplayName.substring(0, 100)
          : rawDisplayName;

      final photo = fbUser.photoURL?.trim();
      final hasValidPhoto = photo != null &&
          photo.isNotEmpty &&
          photo.length <= 2048 &&
          (photo.startsWith('https://') || photo.startsWith('http://'));

      final safeRole = (requestedRole == 'teacher') ? 'teacher' : 'parent';
      await docRef.set({
        'email': fbUser.email ?? '',
        'displayName': displayName,
        'role': safeRole,
        'createdAt': FieldValue.serverTimestamp(),
        if (hasValidPhoto) 'photoURL': photo,
      });
      return safeRole;
    } catch (_) {
      // Firestore may not be provisioned yet; backend SQL role remains available.
      return null;
    }
  }

  /// Updates a user's role in Cloud Firestore `/users/{uid}` (Admin only via firestore.rules).
  Future<void> updateFirestoreUserRole(String firebaseUid, String role) async {
    final db = _firestore;
    if (db == null || firebaseUid.isEmpty) return;
    await db.collection('users').doc(firebaseUid).set(
      {'role': role},
      SetOptions(merge: true),
    );
  }

  Future<void> clearAuthData() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_tokenKey);
    await prefs.remove(_userIdKey);
    await prefs.remove(_usernameKey);
    await prefs.remove(_userRoleKey);
    await prefs.remove(_firebaseUidKey);
  }

  Future<void> signOut() async {
    try {
      if (!kIsWeb && _googleInitialized) {
        await GoogleSignIn.instance.signOut();
      }
    } catch (_) {}
    try {
      await _firebaseAuth?.signOut();
    } catch (_) {}
    await clearAuthData();
  }
}
