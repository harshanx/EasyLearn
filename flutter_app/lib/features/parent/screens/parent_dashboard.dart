import 'dart:convert';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/theme/app_theme.dart';
import '../../../localization/app_localizations.dart';
import '../../../providers/settings_provider.dart';
import '../../../services/api_service.dart';
import '../../../services/auth_service.dart';
import '../../../services/intervention_service.dart';
import '../../../services/screening_service.dart';
import '../../../services/student_service.dart';
import '../../../shared/widgets/clinical_widgets.dart';
import '../../screening/screens/screening_questionnaire_screen.dart';
import '../../screening/screens/screening_result_screen.dart';

class ParentDashboard extends ConsumerStatefulWidget {
  const ParentDashboard({super.key});

  @override
  ConsumerState<ParentDashboard> createState() => _ParentDashboardState();
}

class _ParentDashboardState extends ConsumerState<ParentDashboard> {
  final _studentService = StudentService();
  final _screeningService = ScreeningService();
  final _interventionService = InterventionService();
  final _apiService = ApiService();
  final _authService = AuthService();

  bool _isLoading = true;
  bool _isDetailLoading = false;
  String? _error;

  List<Map<String, dynamic>> _children = [];
  Map<int, Map<String, dynamic>> _latestScreeningByChildId = {};
  int? _selectedChildDbId;
  List<Map<String, dynamic>> _selectedChildScreenings = [];
  List<Map<String, dynamic>> _selectedChildActivities = [];

  @override
  void initState() {
    super.initState();
    _loadChildren();
  }

  @override
  void dispose() {
    _apiService.dispose();
    super.dispose();
  }

  Future<void> _loadChildren() async {
    setState(() {
      _isLoading = true;
      _error = null;
    });

    try {
      final students = await _studentService.getStudents();
      final screenings = await _screeningService.getScreenings();
      final latestMap = <int, Map<String, dynamic>>{};
      for (final sc in screenings) {
        final sid = sc['student_id'];
        if (sid is int) {
          final existing = latestMap[sid];
          if (existing == null || ((sc['id'] as int? ?? 0) > (existing['id'] as int? ?? 0))) {
            latestMap[sid] = sc;
          }
        }
      }

      if (mounted) {
        setState(() {
          _children = students;
          _latestScreeningByChildId = latestMap;
          _isLoading = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _error = e.toString().replaceFirst('Exception: ', '');
          _isLoading = false;
        });
      }
    }
  }

  Future<void> _selectChild(Map<String, dynamic> child) async {
    final childDbId = child['id'] as int;
    setState(() {
      _selectedChildDbId = childDbId;
      _isDetailLoading = true;
      _selectedChildScreenings = [];
      _selectedChildActivities = [];
    });

    try {
      final screenings = await _screeningService.getStudentScreenings(childDbId);
      screenings.sort((a, b) => ((b['id'] as int?) ?? 0).compareTo((a['id'] as int?) ?? 0));

      List<Map<String, dynamic>> activities = [];
      if (screenings.isNotEmpty) {
        final latest = screenings.first;
        final topFeatures = _extractTopFeatures(latest);
        if (topFeatures.isNotEmpty) {
          final recs = await _interventionService.getRecommendations(
            studentId: child['student_id']?.toString(),
            topFeatures: topFeatures,
            riskLevel: (latest['risk_level'] ?? 'Moderate').toString(),
          );
          final list = (recs['recommendations'] as List?) ?? [];
          activities = list
              .map((item) => Map<String, dynamic>.from(
                  (item is Map && item['intervention'] is Map)
                      ? item['intervention'] as Map
                      : item as Map))
              .toList();
        }
      }

      if (activities.isEmpty) {
        activities = (await _interventionService.getInterventions()).take(3).toList();
      }

      if (mounted) {
        setState(() {
          _selectedChildScreenings = screenings;
          _selectedChildActivities = activities;
          _isDetailLoading = false;
        });
      }
    } catch (_) {
      if (mounted) setState(() => _isDetailLoading = false);
    }
  }

  List<String> _extractTopFeatures(Map<String, dynamic> screening) {
    final raw = screening['shap_explanation'];
    Map<String, dynamic> map = {};
    if (raw is String && raw.isNotEmpty) {
      try {
        map = json.decode(raw) as Map<String, dynamic>;
      } catch (_) {}
    } else if (raw is Map<String, dynamic>) {
      map = raw;
    }

    const core = {
      'reading_difficulty',
      'writing_difficulty',
      'math_difficulty',
      'attention_difficulty',
      'memory_difficulty',
      'social_difficulty',
    };

    final entries = map.entries
        .where((e) => core.contains(e.key) && e.value is num)
        .toList()
      ..sort((a, b) =>
          (b.value as num).abs().compareTo((a.value as num).abs()));
    return entries.take(3).map((e) => e.key).toList();
  }

  Future<void> _openAddChildDialog() async {
    final idCtrl = TextEditingController();
    final nameCtrl = TextEditingController();
    final ageCtrl = TextEditingController(text: '8');
    final gradeCtrl = TextEditingController(text: '3');

    final added = await showDialog<bool>(
      context: context,
      builder: (dialogCtx) => AlertDialog(
        title: const Text('Add Child Profile'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: idCtrl,
                decoration: const InputDecoration(labelText: 'Student ID (e.g. STU101)'),
              ),
              TextField(
                controller: nameCtrl,
                decoration: const InputDecoration(labelText: 'Child Full Name'),
              ),
              TextField(
                controller: ageCtrl,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(labelText: 'Age (years)'),
              ),
              TextField(
                controller: gradeCtrl,
                decoration: const InputDecoration(labelText: 'Grade / Class'),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogCtx, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () async {
              final sid = idCtrl.text.trim();
              final name = nameCtrl.text.trim();
              if (sid.isEmpty || name.isEmpty) return;
              try {
                final userId = await _authService.getUserId();
                await _studentService.createStudent(
                  studentId: sid,
                  fullName: name,
                  parentId: userId,
                  age: int.tryParse(ageCtrl.text.trim()),
                  grade: gradeCtrl.text.trim().isEmpty ? null : gradeCtrl.text.trim(),
                );
                if (dialogCtx.mounted) Navigator.pop(dialogCtx, true);
              } catch (e) {
                if (dialogCtx.mounted) {
                  ScaffoldMessenger.of(dialogCtx).showSnackBar(
                    SnackBar(content: Text(e.toString().replaceFirst('Exception: ', ''))),
                  );
                }
              }
            },
            child: const Text('Add'),
          ),
        ],
      ),
    );

    idCtrl.dispose();
    nameCtrl.dispose();
    ageCtrl.dispose();
    gradeCtrl.dispose();

    if (added == true) {
      await _loadChildren();
    }
  }

  Future<void> _openConsentAndReportsDialog(Map<String, dynamic> child) async {
    final childId = child['id'];
    List<dynamic> consents = [];
    List<dynamic> obsSessions = [];
    try {
      consents = await _apiService.get('/api/v1/observations/consents?student_id=$childId') as List;
      obsSessions = await _apiService.get('/api/v1/observations/sessions?student_id=$childId') as List;
    } catch (_) {}

    if (!mounted) return;
    final hasConsent = consents.any((c) => c['consent_status'] == 'granted');

    await showDialog<void>(
      context: context,
      builder: (c) => AlertDialog(
        title: Text("${child['full_name']} · Consent & Reports"),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                hasConsent
                    ? 'Guardian consent is GRANTED on file.'
                    : 'No guardian consent recorded yet for PRASHAST Part-2 / formal screening.',
                style: const TextStyle(fontWeight: FontWeight.w600),
              ),
              const SizedBox(height: 12),
              Text(
                'School Observation Reports (${obsSessions.length})',
                style: const TextStyle(fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 6),
              if (obsSessions.isEmpty)
                const Text('No submitted school observation reports yet.')
              else
                for (final s in obsSessions)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: Text(
                      '• ${s['instrument']} (${s['status']}): ${s['score_summary']?['summary_text'] ?? s['referral_status']}',
                    ),
                  ),
            ],
          ),
        ),
        actions: [
          if (!hasConsent)
            FilledButton(
              onPressed: () async {
                try {
                  final uname = await _authService.getUsername();
                  await _apiService.post('/api/v1/observations/consents', body: {
                    'student_id': childId,
                    'guardian_name': uname ?? 'Parent',
                    'consent_type': 'screening_observation',
                    'consent_status': 'granted',
                  });
                  if (c.mounted) Navigator.pop(c);
                  if (mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(content: Text('Guardian consent recorded.')),
                    );
                  }
                } catch (e) {
                  if (c.mounted) Navigator.pop(c);
                }
              },
              child: const Text('Grant Consent'),
            ),
          TextButton(
            onPressed: () => Navigator.pop(c),
            child: const Text('Close'),
          ),
        ],
      ),
    );
  }

  Future<void> _logout() async {
    await _authService.signOut();
    await ref.read(settingsProvider.notifier).setLoggedInRole(null);
    if (mounted) Navigator.pushReplacementNamed(context, '/login');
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

    Map<String, dynamic>? childData;
    if (_selectedChildDbId != null) {
      for (final c in _children) {
        if (c['id'] == _selectedChildDbId) {
          childData = c;
          break;
        }
      }
    }

    return Scaffold(
      backgroundColor: bg,
      appBar: CupertinoNavigationBar(
        backgroundColor: bg.withValues(alpha: 0.9),
        border: Border(bottom: BorderSide(color: border, width: 0.5)),
        leading: childData != null
            ? CupertinoButton(
                padding: EdgeInsets.zero,
                onPressed: () => setState(() => _selectedChildDbId = null),
                child: Icon(CupertinoIcons.back, color: fg),
              )
            : null,
        middle: Text(
          childData != null
              ? "${childData['full_name']}'s Profile".toUpperCase()
              : l10n.parent.toUpperCase(),
          style: TextStyle(
            fontWeight: FontWeight.bold,
            fontSize: 13,
            letterSpacing: 0.5,
            color: fg,
          ),
        ),
        trailing: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            CupertinoButton(
              padding: EdgeInsets.zero,
              onPressed: () => Navigator.pushNamed(context, '/settings'),
              child: Icon(CupertinoIcons.gear, color: fg, size: 22),
            ),
            CupertinoButton(
              padding: EdgeInsets.zero,
              onPressed: _logout,
              child: Icon(CupertinoIcons.arrow_right_square, color: fg, size: 22),
            ),
          ],
        ),
      ),
      body: SafeArea(
        child: childData == null
            ? _buildProfilesList(l10n, bg, surface, fg, border, textMuted, isDark)
            : _buildChildDetail(l10n, childData, bg, surface, fg, border, textMuted),
      ),
      floatingActionButton: childData != null
          ? FloatingActionButton.extended(
              onPressed: () async {
                final selected = childData!;
                await Navigator.push(
                  context,
                  CupertinoPageRoute(
                    builder: (_) => ScreeningQuestionnaireScreen(
                      studentId: selected['student_id'].toString(),
                      studentName: selected['full_name'].toString(),
                      grade: selected['grade']?.toString(),
                    ),
                  ),
                );
                await _loadChildren();
                await _selectChild(selected);
              },
              backgroundColor: fg,
              foregroundColor: bg,
              elevation: 0,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(26)),
              icon: const Icon(CupertinoIcons.doc_text_search),
              label: const Text(
                'New Screening',
                style: TextStyle(fontWeight: FontWeight.w600, letterSpacing: -0.2),
              ),
            )
          : null,
    );
  }

  Widget _buildProfilesList(AppLocalizations l10n, Color bg, Color surface, Color fg, Color border,
      Color textMuted, bool isDark) {
    return RefreshIndicator(
      onRefresh: _loadChildren,
      child: ListView(
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
        children: [
          Text(
            l10n.myChildren,
            style: TextStyle(
              fontSize: 24,
              fontWeight: FontWeight.w800,
              letterSpacing: -0.8,
              color: fg,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            'Monitor learning screenings and recommended activities.',
            style: TextStyle(
              fontSize: 14,
              color: textMuted,
              letterSpacing: -0.2,
            ),
          ),
          const SizedBox(height: 24),

          if (_isLoading)
            const Center(
              child: Padding(
                padding: EdgeInsets.all(24),
                child: CupertinoActivityIndicator(),
              ),
            )
          else if (_error != null)
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: surface,
                borderRadius: BorderRadius.circular(18),
                border: Border.all(color: border, width: 0.5),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(_error!, style: TextStyle(color: fg, fontSize: 13)),
                  const SizedBox(height: 8),
                  TextButton(onPressed: _loadChildren, child: const Text('Retry')),
                ],
              ),
            )
          else if (_children.isEmpty)
            Container(
              padding: const EdgeInsets.all(20),
              margin: const EdgeInsets.only(bottom: 16),
              decoration: BoxDecoration(
                color: surface,
                borderRadius: BorderRadius.circular(22),
                border: Border.all(color: border, width: 0.5),
              ),
              child: Text(
                'No child profiles added yet. Add your child below to run a screening.',
                style: TextStyle(fontSize: 13, color: textMuted),
              ),
            )
          else
            ..._children.map((child) =>
                _buildChildCard(child, surface, fg, border, textMuted, isDark)),

          const SizedBox(height: 16),
          CupertinoButton(
            padding: const EdgeInsets.symmetric(vertical: 16),
            color: surface,
            borderRadius: BorderRadius.circular(22),
            onPressed: _openAddChildDialog,
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(CupertinoIcons.add, color: fg, size: 20),
                const SizedBox(width: 8),
                Text(
                  'Add Child Profile',
                  style: TextStyle(
                    color: fg,
                    fontWeight: FontWeight.w600,
                    fontSize: 15,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildChildCard(Map<String, dynamic> child, Color surface, Color fg,
      Color border, Color textMuted, bool isDark) {
    final latest = _latestScreeningByChildId[child['id']];
    final riskLabel = (latest?['risk_level'] ?? 'Not Screened').toString();
    final norm = riskLabel.toLowerCase();
    final riskColor = norm == 'elevated'
        ? const Color(0xFFEF4444)
        : (norm == 'moderate' || norm == 'mild')
            ? const Color(0xFFF59E0B)
            : const Color(0xFF10B981);

    final name = (child['full_name'] ?? 'Child').toString();
    final grade = (child['grade'] ?? '-').toString();

    return GestureDetector(
      onTap: () => _selectChild(child),
      child: Container(
        margin: const EdgeInsets.only(bottom: 16),
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(
          color: surface,
          borderRadius: BorderRadius.circular(22),
          border: Border.all(color: border, width: 0.5),
        ),
        child: Row(
          children: [
            Container(
              width: 56,
              height: 56,
              decoration: BoxDecoration(
                color: border,
                borderRadius: BorderRadius.circular(28),
              ),
              child: Center(
                child: Text(
                  name.isNotEmpty ? name[0].toUpperCase() : 'C',
                  style: TextStyle(
                    fontSize: 24,
                    fontWeight: FontWeight.w700,
                    color: fg,
                  ),
                ),
              ),
            ),
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    name,
                    style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w700,
                      letterSpacing: -0.4,
                      color: fg,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Grade $grade • ${child['student_id']}',
                    style: TextStyle(fontSize: 14, color: textMuted),
                  ),
                ],
              ),
            ),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              decoration: BoxDecoration(
                color: riskColor.withValues(alpha: isDark ? 0.2 : 0.12),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Text(
                riskLabel,
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  color: riskColor,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildChildDetail(AppLocalizations l10n, Map<String, dynamic> child,
      Color bg, Color surface, Color fg, Color border, Color textMuted) {
    final name = (child['full_name'] ?? 'Child').toString();
    final latest =
        _selectedChildScreenings.isNotEmpty ? _selectedChildScreenings.first : null;
    final prob = (latest?['model_probability'] as num?)?.toDouble() ?? 0.0;
    final riskText = (latest?['risk_level'] ?? 'Pending').toString();

    return ListView(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
      children: [
        Center(
          child: Column(
            children: [
              Container(
                width: 80,
                height: 80,
                decoration: BoxDecoration(color: border, shape: BoxShape.circle),
                child: Center(
                  child: Text(
                    name.isNotEmpty ? name[0].toUpperCase() : 'C',
                    style: TextStyle(
                      fontSize: 32,
                      fontWeight: FontWeight.w700,
                      color: fg,
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 16),
              Text(
                name,
                style: TextStyle(
                  fontSize: 28,
                  fontWeight: FontWeight.w800,
                  letterSpacing: -0.8,
                  color: fg,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                'Grade ${child['grade'] ?? '-'} • Student ID: ${child['student_id']}',
                style: TextStyle(fontSize: 14, color: textMuted),
              ),
            ],
          ),
        ),
        const SizedBox(height: 28),

        if (_isDetailLoading)
          const Center(child: CupertinoActivityIndicator())
        else ...[
          Row(
            children: [
              Expanded(
                child: Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: surface,
                    borderRadius: BorderRadius.circular(22),
                    border: Border.all(color: border, width: 0.5),
                  ),
                  child: Column(
                    children: [
                      Text(
                        'LATEST INDICATOR',
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                          letterSpacing: 0.5,
                          color: textMuted,
                        ),
                      ),
                      const SizedBox(height: 10),
                      Text(
                        riskText,
                        style: TextStyle(
                          fontSize: 20,
                          fontWeight: FontWeight.w800,
                          color: fg,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        latest == null
                            ? 'No screenings yet'
                            : '${(prob * 100).toStringAsFixed(0)}% confidence',
                        style: TextStyle(fontSize: 12, color: textMuted),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: surface,
                    borderRadius: BorderRadius.circular(22),
                    border: Border.all(color: border, width: 0.5),
                  ),
                  child: Column(
                    children: [
                      Text(
                        'SCREENINGS',
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                          letterSpacing: 0.5,
                          color: textMuted,
                        ),
                      ),
                      const SizedBox(height: 10),
                      Text(
                        '${_selectedChildScreenings.length}',
                        style: TextStyle(
                          fontSize: 24,
                          fontWeight: FontWeight.w800,
                          color: fg,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'Recorded sessions',
                        style: TextStyle(fontSize: 12, color: textMuted),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),

          if (latest != null) ...[
            const SizedBox(height: 16),
            OutlinedButton(
              onPressed: () {
                Navigator.push(
                  context,
                  CupertinoPageRoute(
                    builder: (_) => ScreeningResultScreen(
                      studentId: child['student_id'].toString(),
                      studentName: name,
                      result: latest,
                      scores: const {},
                    ),
                  ),
                );
              },
              child: const Text('View Latest Explainable Report'),
            ),
          ],

          const SizedBox(height: 10),
          OutlinedButton.icon(
            onPressed: () => _openConsentAndReportsDialog(child),
            icon: const Icon(CupertinoIcons.checkmark_shield),
            label: const Text('Guardian Consent & School Reports'),
          ),

          const SizedBox(height: 28),
          Text(
            l10n.recommendedInterventions,
            style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.w700,
              letterSpacing: -0.5,
              color: fg,
            ),
          ),
          const SizedBox(height: 12),
          Container(
            decoration: BoxDecoration(
              color: surface,
              borderRadius: BorderRadius.circular(22),
              border: Border.all(color: border, width: 0.5),
            ),
            child: _selectedChildActivities.isEmpty
                ? Padding(
                    padding: const EdgeInsets.all(16),
                    child: Text(
                      'Run a screening to unlock tailored activity suggestions.',
                      style: TextStyle(color: textMuted, fontSize: 13),
                    ),
                  )
                : Column(
                    children: _selectedChildActivities.asMap().entries.map((entry) {
                      final idx = entry.key;
                      final act = entry.value;
                      final isLast = idx == _selectedChildActivities.length - 1;
                      return Column(
                        children: [
                          ListTile(
                            leading: Icon(CupertinoIcons.lightbulb, color: fg),
                            title: Text(
                              (act['title'] ?? 'Activity').toString(),
                              style: TextStyle(
                                fontWeight: FontWeight.w600,
                                color: fg,
                              ),
                            ),
                            subtitle: Text(
                              '${act['category'] ?? 'general'} • ${act['duration_minutes'] ?? 15} min\n${act['description'] ?? ''}',
                              style: TextStyle(fontSize: 12, color: textMuted),
                            ),
                            onTap: () => showInterventionDetailDialog(context, act),
                          ),
                          if (!isLast)
                            Divider(color: border, height: 1, thickness: 0.5),
                        ],
                      );
                    }).toList(),
                  ),
          ),
        ],
        const SizedBox(height: 80),
      ],
    );
  }
}
