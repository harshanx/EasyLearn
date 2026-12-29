import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:learning_difficulty_screening/localization/app_localizations.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'core/theme/app_theme.dart';
import 'firebase_options.dart';
import 'providers/settings_provider.dart';
import 'features/auth/screens/login_screen.dart';
import 'features/parent/screens/parent_dashboard.dart';
import 'features/teacher/screens/teacher_dashboard.dart';
import 'features/settings/screens/settings_screen.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  try {
    await Firebase.initializeApp(
      options: DefaultFirebaseOptions.currentPlatform,
    );
  } catch (_) {
    // Allow boot on platforms/tests where Firebase is not configured.
  }

  final prefs = await SharedPreferences.getInstance();

  runApp(
    ProviderScope(
      overrides: [
        settingsProvider.overrideWith((ref) => SettingsNotifier(prefs)),
      ],
      child: const MyApp(),
    ),
  );
}

class MyApp extends ConsumerWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final settings = ref.watch(settingsProvider);

    Widget initialScreen;
    if (settings.loggedInRole == 'parent') {
      initialScreen = const ParentDashboard();
    } else if (settings.loggedInRole == 'teacher') {
      initialScreen = const TeacherDashboard();
    } else {
      initialScreen = const LoginScreen();
    }

    return MaterialApp(
      title: 'Learning Support AI',
      debugShowCheckedModeBanner: false,
      themeMode: settings.themeMode,
      theme: AppTheme.getLightTheme(
        highContrast: settings.highContrast,
        textScaleFactor: settings.textSizeMultiplier,
      ),
      darkTheme: AppTheme.getDarkTheme(
        highContrast: settings.highContrast,
        textScaleFactor: settings.textSizeMultiplier,
      ),
      locale: settings.locale,
      localizationsDelegates: const [
        AppLocalizations.delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      supportedLocales: const [
        Locale('en', ''),
        Locale('ml', ''),
        Locale('hi', ''),
      ],
      home: initialScreen,
      routes: {
        '/login': (context) => const LoginScreen(),
        '/parent-dashboard': (context) => const ParentDashboard(),
        '/teacher-dashboard': (context) => const TeacherDashboard(),
        '/settings': (context) => const SettingsScreen(),
      },
    );
  }
}
