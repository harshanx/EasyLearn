import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Riverpod state notifier toggling between Demo Mode (`false`) and API Mode (`true`).
///
/// Defined for toggling backend connectivity; not yet wired into [LoginScreen].
class ApiModeNotifier extends StateNotifier<bool> {
  ApiModeNotifier() : super(false); // Default to demo mode (false)
  
  void setApiMode(bool isEnabled) {
    state = isEnabled;
  }
  
  void toggleApiMode() {
    state = !state;
  }
}

final apiModeProvider = StateNotifierProvider<ApiModeNotifier, bool>((ref) {
  return ApiModeNotifier();
});
