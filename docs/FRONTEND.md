# Frontend Architecture (`flutter_app`)

The EasyLearn frontend is a Flutter application (`SDK ^3.10.8`) using **Riverpod** for state management, **SharedPreferences** for local persistence, **Google Fonts** (`Manrope` & `Hanken Grotesk`) for Apple HIG "Quiet Monochrome" styling, and **Flutter `gen-l10n`** for trilingual localization.

---

## 1. Entry Point, State Management & Persistence

```mermaid
flowchart LR
    Main["main.dart\nWidgetsFlutterBinding + SharedPreferences"] --> Scope["ProviderScope\noverride settingsProvider"]
    Scope --> MyApp["MyApp (ConsumerWidget)"]
    MyApp -->|"watches"| SettingsProv["settingsProvider\n(SettingsNotifier)"]
    SettingsProv -->|"reads/writes"| Prefs[("SharedPreferences")]
    Login["LoginScreen"] -->|"calls setLoggedInRole()"| SettingsProv
    SettingsScreen["SettingsScreen"] -->|"updates theme, locale,\ntextScale, highContrast, reduceMotion"| SettingsProv
```

### Riverpod Providers

| Provider | File | State Type | Persisted Keys (`SharedPreferences`) |
| :--- | :--- | :--- | :--- |
| `settingsProvider` | [settings_provider.dart](file:///home/vishnu-prakash-p-k/Ubuntu_Restored_Backup/EasyLearn/flutter_app/lib/providers/settings_provider.dart) | `SettingsState` | `theme_mode`, `language_code`, `text_size_multiplier`, `high_contrast`, `reduce_motion`, `logged_in_role` |
| `apiModeProvider` | [api_mode_provider.dart](file:///home/vishnu-prakash-p-k/Ubuntu_Restored_Backup/EasyLearn/flutter_app/lib/providers/api_mode_provider.dart) | `bool` (default `false`) | In-memory only; **currently unused by UI screens** |

### Startup Routing (`main.dart`)

On startup, `MyApp.build()` inspects `settings.loggedInRole` to select `home`:
- `'parent'` -> `ParentDashboard`
- `'teacher'` -> `TeacherDashboard`
- `'student'` -> `StudentDashboard`
- `'admin'` -> `AdminDashboard`
- `null` / other -> `LoginScreen`

Named routes registered in `MaterialApp.routes`: `/login`, `/parent-dashboard`, `/teacher-dashboard`, `/student-dashboard`, `/admin-dashboard`, `/settings`.

---

## 2. Theme & Design System

[app_theme.dart](file:///home/vishnu-prakash-p-k/Ubuntu_Restored_Backup/EasyLearn/flutter_app/lib/core/theme/app_theme.dart) (re-exported via [core/config/app_theme.dart](file:///home/vishnu-prakash-p-k/Ubuntu_Restored_Backup/EasyLearn/flutter_app/lib/core/config/app_theme.dart)) implements the **Quiet Monochrome** specification from `stitch_monochrome_hig_design_system`:

- **Typography:** `Manrope` for display/headlines, `Hanken Grotesk` for body/labels, scaled dynamically by `textScaleFactor` (`1.0`, `1.2`, `1.4`).
- **Surfaces & Borders:** Zero-elevation cards (`20px` radius) with `0.5px` hairline borders (`#E5E5EA` light / `#38383A` dark), increasing to `1.5px` when `highContrast` is enabled.
- **Monochrome Risk Badges (`AppTheme.buildRiskBadge`):** Maps `None`/`Low`, `Mild`, `Moderate`, and `Elevated` to pure white-with-border, light gray, charcoal, and pitch black pills.
- **Mixed-Era Screens:** `LoginScreen`, `TeacherDashboard`, `ScreeningQuestionnaireScreen`, `ScreeningResultScreen`, and `SettingsScreen` use the monochrome palette, whereas `ParentDashboard`, `StudentDashboard`, `AdminDashboard`, and `RiskIndicator` retain earlier Phase 1 indigo/emerald/amber/red Material styling.

---

## 3. Screens & Navigation Flows

```mermaid
flowchart TD
    Login["LoginScreen"] -->|"role == teacher"| Teacher["TeacherDashboard"]
    Login -->|"role == parent"| Parent["ParentDashboard"]
    Login -->|"role == student"| Student["StudentDashboard"]
    Login -->|"role == admin"| Admin["AdminDashboard"]
    Login -->|"Settings link"| Settings["SettingsScreen"]

    Teacher -->|"Tap student / Start Screen"| Quest["ScreeningQuestionnaireScreen"]
    Parent -->|"Tap New Screening"| Quest
    Quest -->|"POST /api/v1/screenings/predict"| Result["ScreeningResultScreen"]
    Result -->|"POST /api/v1/interventions/recommend"| Result
```

### Screen Inventory

1. **[login_screen.dart](file:///home/vishnu-prakash-p-k/Ubuntu_Restored_Backup/EasyLearn/flutter_app/lib/features/auth/screens/login_screen.dart)**
   - Role selector (`AppRole`: `teacher`, `parent`, `student`, `admin`), identifier field, obscured password field.
   - **Developer bypass:** Entering `harshanpv3@gmail.com` (with any non-empty password) opens the target portal wrapped in a `CupertinoNavigationBar` with a `Master Role Switcher` menu (`isSuperAdmin: true`).
   - **Important:** `_handleLogin()` currently waits `500ms` and navigates locally without calling `UserService.login()`.
2. **[teacher_dashboard.dart](file:///home/vishnu-prakash-p-k/Ubuntu_Restored_Backup/EasyLearn/flutter_app/lib/features/teacher/screens/teacher_dashboard.dart)**
   - Displays Classroom 4-B metrics, search bar, risk filter chips (`all`, `elevated`, `moderate`, `pending`), and a hardcoded list of 5 students (`STU001`–`STU005`).
   - Tapping any student opens `ScreeningQuestionnaireScreen`.
3. **[screening_questionnaire_screen.dart](file:///home/vishnu-prakash-p-k/Ubuntu_Restored_Backup/EasyLearn/flutter_app/lib/features/screening/screens/screening_questionnaire_screen.dart)**
   - Collects 1–5 Likert ratings across 6 domains: `reading_difficulty`, `writing_difficulty`, `math_difficulty`, `attention_difficulty`, `memory_difficulty`, `social_difficulty`.
   - Includes 6 toggleable `_clinicalTags` (`Reverses Letters`, `High Distractibility`, etc.) — currently UI-only and not sent in the API payload.
   - Submits `_scores` via `ScreeningService.predictScreening()` and navigates to `ScreeningResultScreen`.
4. **[screening_result_screen.dart](file:///home/vishnu-prakash-p-k/Ubuntu_Restored_Backup/EasyLearn/flutter_app/lib/features/screening/screens/screening_result_screen.dart)**
   - Renders risk badge, confidence percentage, segmented 4-class probability bar (`class_probabilities` with fallback mock values if `null`), diverging horizontal SHAP bars (`shap_explanation`), static `Clinical Synthesis` quote, and recommended interventions fetched via `InterventionService.getRecommendations(studentAge: 9, studentGrade: '4', ...)`.
5. **[parent_dashboard.dart](file:///home/vishnu-prakash-p-k/Ubuntu_Restored_Backup/EasyLearn/flutter_app/lib/features/parent/screens/parent_dashboard.dart)**
   - Shows two hardcoded children (`C001` Alex, `C002` Rahul), `RiskIndicator` card, difficulty factors, assigned activities, and a `New Screening` button launching `ScreeningQuestionnaireScreen`.
6. **[student_dashboard.dart](file:///home/vishnu-prakash-p-k/Ubuntu_Restored_Backup/EasyLearn/flutter_app/lib/features/student/screens/student_dashboard.dart)** & **[admin_dashboard.dart](file:///home/vishnu-prakash-p-k/Ubuntu_Restored_Backup/EasyLearn/flutter_app/lib/features/admin/screens/admin_dashboard.dart)**
   - Static prototype dashboards displaying mock daily tasks (`StudentDashboard`) and static health indicators/audit logs (`AdminDashboard`, showing `"RF-1.2 (Prototype)"` and Phase 1 disabled snackbars).
7. **[settings_screen.dart](file:///home/vishnu-prakash-p-k/Ubuntu_Restored_Backup/EasyLearn/flutter_app/lib/features/settings/screens/settings_screen.dart)**
   - Live text-scale preview card, theme mode radio list (`light`, `dark`, `system`), text scale slider (`1.0` / `1.2` / `1.4`), high-contrast and reduce-motion switches, and language dropdown (`en`, `ml`, `hi`).

---

## 4. Localization (`lib/localization/`)

Configured in [l10n.yaml](file:///home/vishnu-prakash-p-k/Ubuntu_Restored_Backup/EasyLearn/flutter_app/l10n.yaml) (`nullable-getter: false`, output class `AppLocalizations`):
- `app_en.arb` (English template)
- `app_ml.arb` (Malayalam)
- `app_hi.arb` (Hindi)

Note: Some newer monochrome screens (`TeacherDashboard`, `ScreeningQuestionnaireScreen`, `ScreeningResultScreen`, `LoginScreen`) use hardcoded English copy rather than `AppLocalizations.of(context)`.

---

## 5. Service Layer & Known Integration Bugs

```mermaid
sequenceDiagram
    participant Screen as "ScreeningQuestionnaireScreen"
    participant SS as "ScreeningService"
    participant Api as "ApiService"
    participant Auth as "AuthService"
    participant Backend as "FastAPI (ApiConfig.baseUrl)"

    Screen->>SS: predictScreening(studentId, _scores)
    SS->>Api: post("/api/v1/screenings/predict", body)
    Api->>Auth: getToken()
    Auth-->>Api: JWT or null
    Api->>Backend: POST http://10.0.2.2:8000/api/v1/screenings/predict
    Backend-->>Api: ScreeningResponse JSON object
    Api-->>SS: Map<String, dynamic>
    SS-->>Screen: Map<String, dynamic>
```

### Known Service-Layer Bugs Found During Code Review
1. **Emulator-only `baseUrl`:** [api_config.dart](file:///home/vishnu-prakash-p-k/Ubuntu_Restored_Backup/EasyLearn/flutter_app/lib/services/api_config.dart#L4) hardcodes `http://10.0.2.2:8000`, which times out on Web, Linux, and Windows unless changed to `http://127.0.0.1:8000`.
2. **OAuth2 Login Content-Type mismatch:** [UserService.login](file:///home/vishnu-prakash-p-k/Ubuntu_Restored_Backup/EasyLearn/flutter_app/lib/services/user_service.dart#L75-L82) sends JSON via `ApiService.post()`, whereas `/api/v1/auth/login` uses `OAuth2PasswordRequestForm` (`application/x-www-form-urlencoded`).
3. **List response cast failure:** [ApiService._handleResponse](file:///home/vishnu-prakash-p-k/Ubuntu_Restored_Backup/EasyLearn/flutter_app/lib/services/api_service.dart#L104) casts decoded JSON to `Map<String, dynamic>`, whereas `StudentService.getStudents()`, `ScreeningService.getScreenings()`, `ScreeningService.getStudentScreenings()`, and `InterventionService.getInterventions()` cast the return value to `List?`, and `UserService.getUsers()` reads `response['users']` while `/api/v1/users/` returns a JSON array.
4. **Outdated widget test:** [widget_test.dart](file:///home/vishnu-prakash-p-k/Ubuntu_Restored_Backup/EasyLearn/flutter_app/test/widget_test.dart) still asserts `Icons.psychology`, `'DEMO ROLE BYPASS'`, and `TextFormField`, which were removed in the monochrome `LoginScreen` redesign.
