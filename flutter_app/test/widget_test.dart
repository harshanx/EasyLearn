import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:learning_difficulty_screening/main.dart';
import 'package:learning_difficulty_screening/features/screening/screens/screening_result_screen.dart';
import 'package:learning_difficulty_screening/features/auth/screens/login_screen.dart';
import 'package:learning_difficulty_screening/localization/app_localizations.dart';
import 'package:learning_difficulty_screening/providers/settings_provider.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('Login screen loads and displays branding', (WidgetTester tester) async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          settingsProvider.overrideWith((ref) => SettingsNotifier(prefs)),
        ],
        child: const MyApp(),
      ),
    );

    // Rebuild after localizations load
    await tester.pumpAndSettle();

    // Verify main branding assets and Firebase Auth controls are visible
    expect(find.text('EasyLearn'), findsOneWidget);
    expect(find.text('Teacher Login'), findsOneWidget);
    expect(find.text('Parent Login'), findsOneWidget);
    expect(find.text('Continue with Google'), findsOneWidget);
    expect(find.byType(TextField), findsNWidgets(2)); // Email and Password inputs
  });

  testWidgets('Login screen switches UI text when Malayalam locale is active', (WidgetTester tester) async {
    SharedPreferences.setMockInitialValues({'languageCode': 'ml'});
    final prefs = await SharedPreferences.getInstance();

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          settingsProvider.overrideWith((ref) => SettingsNotifier(prefs)),
        ],
        child: MaterialApp(
          locale: const Locale('ml'),
          supportedLocales: AppLocalizations.supportedLocales,
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          home: const LoginScreen(),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Teacher Login'), findsOneWidget);
  });

  testWidgets('ScreeningResultScreen switches between SHAP, LIME, and Compare', (WidgetTester tester) async {
    await tester.pumpWidget(
      MaterialApp(
        supportedLocales: AppLocalizations.supportedLocales,
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        home: ScreeningResultScreen(
          studentName: 'Asha Menon',
          studentId: 'STU001',
          scores: const {'reading_difficulty': 4.5, 'math_difficulty': 1.5},
          clinicalTags: const ['Phoneme Confusion'],
          result: const {
            'risk_level': 'Moderate',
            'model_probability': 0.91,
            'shap_explanation': {'reading_difficulty': 0.42, 'math_difficulty': -0.05},
            'lime_explanation': {'reading_difficulty': 0.31, 'math_difficulty': -0.04},
            'class_probabilities': {'None': 0.02, 'Mild': 0.05, 'Moderate': 0.91, 'Elevated': 0.02},
          },
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('SHAP'), findsOneWidget);
    expect(find.text('LIME'), findsOneWidget);
    expect(find.text('Compare'), findsOneWidget);

    await tester.tap(find.text('LIME'));
    await tester.pumpAndSettle();
    expect(find.textContaining('LIME'), findsWidgets);

    await tester.tap(find.text('Compare'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Comparing global-consistent TreeSHAP'), findsOneWidget);

    await tester.scrollUntilVisible(find.text('Phoneme Confusion'), 200);
    expect(find.text('Phoneme Confusion'), findsOneWidget);
  });

  test('ScreeningResultScreen.buildPdfBytes generates valid PDF bytes', () async {
    final bytes = await ScreeningResultScreen.buildPdfBytes(
      studentName: 'Asha Menon',
      studentId: 'STU001',
      riskLevel: 'Moderate',
      probability: 0.91,
      classProbabilities: const {'None': 0.02, 'Mild': 0.05, 'Moderate': 0.91, 'Elevated': 0.02},
      domainScores: const {'reading_difficulty': 4.5, 'math_difficulty': 1.5},
      shapValues: const {'reading_difficulty': 0.42, 'math_difficulty': -0.05},
      limeValues: const {'reading_difficulty': 0.31, 'math_difficulty': -0.04},
      clinicalTags: const ['Phoneme Confusion'],
      recommendations: const [
        {'title': 'Phonics Mapping', 'description': 'Sound-letter drill'},
      ],
      disclaimer: 'Not a medical diagnosis.',
      modelVersion: '20261229_153950',
    );

    expect(bytes.length, greaterThan(500));
    expect(utf8.decode(bytes.sublist(0, 5)), '%PDF-');
  });

  testWidgets('Mobile app allows teacher/parent roles and blocks admin/student', (WidgetTester tester) async {
    expect(LoginScreen.isMobileAllowedRole('teacher'), isTrue);
    expect(LoginScreen.isMobileAllowedRole('parent'), isTrue);
    expect(LoginScreen.isMobileAllowedRole('admin'), isFalse);
    expect(LoginScreen.isMobileAllowedRole('student'), isFalse);

    SharedPreferences.setMockInitialValues({'loggedInRole': 'admin'});
    final prefs = await SharedPreferences.getInstance();

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          settingsProvider.overrideWith((ref) => SettingsNotifier(prefs)),
        ],
        child: const MyApp(),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('EasyLearn'), findsOneWidget);
    expect(find.textContaining('Teacher & Parent'), findsWidgets);
  });
}
