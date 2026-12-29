import 'package:firebase_auth/firebase_auth.dart' show FirebaseAuthException;
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme/app_theme.dart';
import '../../../localization/app_localizations.dart';
import '../../../providers/settings_provider.dart';
import '../../../services/auth_service.dart';
import '../../../services/user_service.dart';
import '../../parent/screens/parent_dashboard.dart';
import '../../teacher/screens/teacher_dashboard.dart';

class LoginScreen extends ConsumerStatefulWidget {
  const LoginScreen({super.key});

  /// Mobile app restricts login strictly to Teacher and Parent roles;
  /// Admin workflows live on the separate web portal.
  static bool isMobileAllowedRole(String role) {
    final normalized = role.trim().toLowerCase();
    return normalized == 'teacher' || normalized == 'parent';
  }

  @override
  ConsumerState<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends ConsumerState<LoginScreen> {
  final _nameController = TextEditingController();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  final _authService = AuthService();
  final _userService = UserService();

  String _selectedLoginRole = 'teacher';
  bool _isRegisterMode = false;
  bool _obscurePassword = true;
  bool _isLoading = false;

  @override
  void dispose() {
    _nameController.dispose();
    _emailController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  void _showMessage(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  void _navigateForRole(String role) {
    final normalized = role.trim().toLowerCase();
    if (!LoginScreen.isMobileAllowedRole(normalized)) return;

    ref.read(settingsProvider.notifier).setLoggedInRole(normalized);

    final Widget destination = normalized == 'teacher'
        ? const TeacherDashboard()
        : const ParentDashboard();

    Navigator.of(context).pushReplacement(
      CupertinoPageRoute(builder: (_) => destination),
    );
  }

  Future<void> _completeFirebaseSignIn({String? fallbackDisplayName}) async {
    final syncedUser = await _userService.syncFirebaseSession(
      fallbackDisplayName: fallbackDisplayName,
      requestedRole: _selectedLoginRole,
    );
    final role = (syncedUser['effective_role'] ??
            syncedUser['role'] ??
            'parent')
        .toString()
        .trim()
        .toLowerCase();
    if (!LoginScreen.isMobileAllowedRole(role)) {
      await _authService.signOut();
      await ref.read(settingsProvider.notifier).setLoggedInRole(null);
      if (!mounted) return;
      _showMessage(
        'This app supports Teacher and Parent accounts only. Please use the web portal for Admin access.',
      );
      return;
    }
    if (!mounted) return;
    _navigateForRole(role);
  }

  String _readableAuthError(Object e) {
    if (e is FirebaseAuthException) {
      switch (e.code) {
        case 'user-not-found':
        case 'wrong-password':
        case 'invalid-credential':
          return 'Invalid email or password.';
        case 'email-already-in-use':
          return 'An account already exists with this email.';
        case 'weak-password':
          return 'Password must be at least 6 characters.';
        case 'invalid-email':
          return 'Please enter a valid email address.';
        case 'network-request-failed':
          return 'Network error. Check your internet connection.';
        default:
          return e.message ?? 'Authentication failed (${e.code}).';
      }
    }
    return e.toString().replaceFirst('Exception: ', '');
  }

  Future<void> _handleEmailAuth() async {
    final email = _emailController.text.trim();
    final password = _passwordController.text;
    final fullName = _nameController.text.trim();

    if (email.isEmpty || password.isEmpty) {
      _showMessage('Please enter your email and password.');
      return;
    }
    if (_isRegisterMode && fullName.isEmpty) {
      _showMessage('Please enter your full name.');
      return;
    }

    setState(() => _isLoading = true);
    try {
      if (_isRegisterMode) {
        await _authService.registerWithEmail(
          email: email,
          password: password,
          displayName: fullName,
        );
      } else {
        await _authService.signInWithEmail(
          email: email,
          password: password,
        );
      }
      await _completeFirebaseSignIn(fallbackDisplayName: fullName);
    } catch (e) {
      _showMessage(_readableAuthError(e));
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Future<void> _handleGoogleSignIn() async {
    setState(() => _isLoading = true);
    try {
      await _authService.signInWithGoogle();
      await _completeFirebaseSignIn();
    } catch (e) {
      _showMessage(_readableAuthError(e));
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Future<void> _handleForgotPassword() async {
    final controller = TextEditingController(text: _emailController.text.trim());
    final targetEmail = await showDialog<String>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Reset Password'),
        content: TextField(
          controller: controller,
          keyboardType: TextInputType.emailAddress,
          decoration: const InputDecoration(
            labelText: 'Account Email',
            hintText: 'parent@example.com',
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, controller.text.trim()),
            child: const Text('Send Reset Link'),
          ),
        ],
      ),
    );
    controller.dispose();

    if (targetEmail == null || targetEmail.isEmpty) return;
    try {
      await _authService.sendPasswordResetEmail(targetEmail);
      _showMessage('Password reset email sent to $targetEmail.');
    } catch (e) {
      _showMessage(_readableAuthError(e));
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final isDark = Theme.of(context).brightness == Brightness.dark;

    final bg = isDark ? AppTheme.darkBackground : const Color(0xFFFFFFFF);
    final surface = isDark ? AppTheme.darkSurface : const Color(0xFFF7F7F9);
    final fg = isDark ? const Color(0xFFFFFFFF) : const Color(0xFF0A0A0A);
    final border = isDark ? AppTheme.darkHairline : const Color(0xFFE5E5EA);
    final textMuted = isDark ? AppTheme.ashGray : const Color(0xFF666666);
    final textSubtle = isDark ? AppTheme.slateGray : const Color(0xFFA1A1A6);

    return Scaffold(
      backgroundColor: bg,
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            physics: const BouncingScrollPhysics(),
            padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 440),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const SizedBox(height: 16),
                  Center(
                    child: Text(
                      'EasyLearn',
                      style: TextStyle(
                        fontSize: 34,
                        fontWeight: FontWeight.w800,
                        letterSpacing: -0.8,
                        color: fg,
                      ),
                    ),
                  ),
                  const SizedBox(height: 6),
                  Center(
                    child: Text(
                      'Teacher & Parent Learning Screening App',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 14,
                        color: textMuted,
                        letterSpacing: -0.2,
                      ),
                    ),
                  ),
                  const SizedBox(height: 28),

                  // Teacher Login / Parent Login Switch (when signing in)
                  if (!_isRegisterMode)
                    Container(
                      padding: const EdgeInsets.all(4),
                      decoration: BoxDecoration(
                        color: surface,
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(color: border, width: 0.5),
                      ),
                      child: Row(
                        children: [
                          Expanded(
                            child: GestureDetector(
                              onTap: () => setState(() => _selectedLoginRole = 'teacher'),
                              child: Container(
                                padding: const EdgeInsets.symmetric(vertical: 10),
                                decoration: BoxDecoration(
                                  color: _selectedLoginRole == 'teacher' ? fg : Colors.transparent,
                                  borderRadius: BorderRadius.circular(10),
                                ),
                                child: Center(
                                  child: Text(
                                    'Teacher Login',
                                    style: TextStyle(
                                      fontSize: 13,
                                      fontWeight: FontWeight.w700,
                                      color: _selectedLoginRole == 'teacher' ? bg : textMuted,
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ),
                          Expanded(
                            child: GestureDetector(
                              onTap: () => setState(() => _selectedLoginRole = 'parent'),
                              child: Container(
                                padding: const EdgeInsets.symmetric(vertical: 10),
                                decoration: BoxDecoration(
                                  color: _selectedLoginRole == 'parent' ? fg : Colors.transparent,
                                  borderRadius: BorderRadius.circular(10),
                                ),
                                child: Center(
                                  child: Text(
                                    'Parent Login',
                                    style: TextStyle(
                                      fontSize: 13,
                                      fontWeight: FontWeight.w700,
                                      color: _selectedLoginRole == 'parent' ? bg : textMuted,
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    )
                  else
                    Center(
                      child: Text(
                        _selectedLoginRole == 'teacher'
                            ? 'Create Teacher Account'
                            : 'Create Parent Account',
                        style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w700,
                          color: fg,
                        ),
                      ),
                    ),
                  const SizedBox(height: 16),

                  // Credentials Inset Card
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
                    decoration: BoxDecoration(
                      color: surface,
                      borderRadius: BorderRadius.circular(22),
                      border: Border.all(color: border, width: 0.5),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        if (_isRegisterMode) ...[
                          TextField(
                            controller: _nameController,
                            textCapitalization: TextCapitalization.words,
                            style: TextStyle(fontSize: 15, color: fg),
                            decoration: InputDecoration(
                              hintText: 'Full Name',
                              hintStyle: TextStyle(fontSize: 15, color: textSubtle),
                              border: InputBorder.none,
                              contentPadding: const EdgeInsets.symmetric(vertical: 18),
                              prefixIcon: Padding(
                                padding: const EdgeInsets.only(right: 12),
                                child: Icon(CupertinoIcons.person, size: 20, color: textMuted),
                              ),
                              prefixIconConstraints: const BoxConstraints(minWidth: 32),
                            ),
                          ),
                          Divider(height: 1, color: border, thickness: 0.5),
                        ],
                        TextField(
                          controller: _emailController,
                          keyboardType: TextInputType.emailAddress,
                          style: TextStyle(fontSize: 15, color: fg),
                          decoration: InputDecoration(
                            hintText: l10n.email,
                            hintStyle: TextStyle(fontSize: 15, color: textSubtle),
                            border: InputBorder.none,
                            contentPadding: const EdgeInsets.symmetric(vertical: 18),
                            prefixIcon: Padding(
                              padding: const EdgeInsets.only(right: 12),
                              child: Icon(CupertinoIcons.mail, size: 20, color: textMuted),
                            ),
                            prefixIconConstraints: const BoxConstraints(minWidth: 32),
                          ),
                        ),
                        Divider(height: 1, color: border, thickness: 0.5),
                        TextField(
                          controller: _passwordController,
                          obscureText: _obscurePassword,
                          style: TextStyle(fontSize: 15, color: fg),
                          decoration: InputDecoration(
                            hintText: l10n.password,
                            hintStyle: TextStyle(fontSize: 15, color: textSubtle),
                            border: InputBorder.none,
                            contentPadding: const EdgeInsets.symmetric(vertical: 18),
                            prefixIcon: Padding(
                              padding: const EdgeInsets.only(right: 12),
                              child: Icon(CupertinoIcons.lock, size: 20, color: textMuted),
                            ),
                            prefixIconConstraints: const BoxConstraints(minWidth: 32),
                            suffixIcon: CupertinoButton(
                              padding: EdgeInsets.zero,
                              minimumSize: Size.zero,
                              onPressed: () =>
                                  setState(() => _obscurePassword = !_obscurePassword),
                              child: Icon(
                                _obscurePassword
                                    ? CupertinoIcons.eye
                                    : CupertinoIcons.eye_slash,
                                size: 18,
                                color: textSubtle,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 22),

                  if (_isLoading)
                    const Center(
                      child: Padding(
                        padding: EdgeInsets.all(14),
                        child: CupertinoActivityIndicator(),
                      ),
                    )
                  else ...[
                    SizedBox(
                      height: 52,
                      child: CupertinoButton(
                        padding: EdgeInsets.zero,
                        color: fg,
                        borderRadius: BorderRadius.circular(9999),
                        onPressed: _handleEmailAuth,
                        child: Center(
                          child: Text(
                            _isRegisterMode ? l10n.register : l10n.continueText,
                            style: TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w700,
                              color: bg,
                            ),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 12),
                    SizedBox(
                      height: 50,
                      child: OutlinedButton.icon(
                        onPressed: _handleGoogleSignIn,
                        icon: Icon(CupertinoIcons.globe, size: 18, color: fg),
                        label: Text(
                          l10n.continueWithGoogle,
                          style: TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w600,
                            color: fg,
                          ),
                        ),
                        style: OutlinedButton.styleFrom(
                          backgroundColor: surface,
                          side: BorderSide(color: border, width: 0.8),
                          shape: const StadiumBorder(),
                        ),
                      ),
                    ),
                  ],
                  const SizedBox(height: 24),

                  Wrap(
                    alignment: WrapAlignment.center,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    runSpacing: 6,
                    children: [
                      GestureDetector(
                        onTap: _handleForgotPassword,
                        child: Text(
                          l10n.forgotPassword,
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                            color: textMuted,
                          ),
                        ),
                      ),
                      Container(
                        width: 4,
                        height: 4,
                        margin: const EdgeInsets.symmetric(horizontal: 12),
                        decoration: BoxDecoration(
                          color: border,
                          shape: BoxShape.circle,
                        ),
                      ),
                      GestureDetector(
                        onTap: () => setState(() => _isRegisterMode = !_isRegisterMode),
                        child: Text(
                          _isRegisterMode
                              ? 'Already have an account? Sign In'
                              : (_selectedLoginRole == 'teacher'
                                  ? 'No account? Create one as Teacher'
                                  : 'No account? Create one as Parent'),
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                            color: fg,
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
