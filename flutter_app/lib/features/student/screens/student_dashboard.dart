import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../../core/theme/app_theme.dart';
import '../../../localization/app_localizations.dart';
import '../../../providers/settings_provider.dart';
import '../../../services/auth_service.dart';
import '../../../services/intervention_service.dart';
import '../../../shared/widgets/clinical_widgets.dart';

class StudentDashboard extends ConsumerStatefulWidget {
  const StudentDashboard({super.key});

  @override
  ConsumerState<StudentDashboard> createState() => _StudentDashboardState();
}

class _StudentDashboardState extends ConsumerState<StudentDashboard> {
  final _interventionService = InterventionService();
  final _authService = AuthService();

  bool _isLoading = true;
  String? _error;
  List<Map<String, dynamic>> _activities = [];
  Set<int> _completedIds = {};
  String _username = 'Student';

  @override
  void initState() {
    super.initState();
    _loadActivities();
  }

  Future<void> _loadActivities() async {
    setState(() {
      _isLoading = true;
      _error = null;
    });

    try {
      final prefs = await SharedPreferences.getInstance();
      final savedDone = prefs.getStringList('student_done_interventions') ?? [];
      final uname = await _authService.getUsername();
      final items = await _interventionService.getInterventions();

      if (mounted) {
        setState(() {
          _username = (uname != null && uname.isNotEmpty) ? uname : 'Student';
          _completedIds = savedDone.map(int.tryParse).whereType<int>().toSet();
          _activities = items;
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

  Future<void> _toggleCompleted(int id) async {
    final next = Set<int>.from(_completedIds);
    if (next.contains(id)) {
      next.remove(id);
    } else {
      next.add(id);
    }
    final prefs = await SharedPreferences.getInstance();
    await prefs.setStringList(
      'student_done_interventions',
      next.map((e) => e.toString()).toList(),
    );
    if (mounted) setState(() => _completedIds = next);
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
    final textSubtle = isDark ? AppTheme.slateGray : const Color(0xFFA1A1A6);

    final completedCount =
        _activities.where((a) => _completedIds.contains(a['id'])).length;
    final totalCount = _activities.length;
    final progress = totalCount == 0 ? 0.0 : completedCount / totalCount;

    return Scaffold(
      backgroundColor: bg,
      appBar: CupertinoNavigationBar(
        backgroundColor: bg.withValues(alpha: 0.9),
        border: Border(bottom: BorderSide(color: border, width: 0.5)),
        middle: Text(
          l10n.student.toUpperCase(),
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
        child: RefreshIndicator(
          onRefresh: _loadActivities,
          child: ListView(
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
            children: [
              Text(
                '${l10n.welcome}, $_username',
                style: TextStyle(
                  fontSize: 24,
                  fontWeight: FontWeight.w800,
                  letterSpacing: -0.8,
                  color: fg,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                'Tap any activity below to read instructions and mark it done.',
                style: TextStyle(
                  fontSize: 14,
                  color: textMuted,
                  letterSpacing: -0.2,
                ),
              ),
              const SizedBox(height: 28),

              Text(
                l10n.myProgress,
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 0.5,
                  color: textMuted,
                ),
              ),
              const SizedBox(height: 12),
              Container(
                padding: const EdgeInsets.all(20),
                decoration: BoxDecoration(
                  color: surface,
                  borderRadius: BorderRadius.circular(22),
                  border: Border.all(color: border, width: 0.5),
                ),
                child: Row(
                  children: [
                    SizedBox(
                      height: 56,
                      width: 56,
                      child: CircularProgressIndicator(
                        value: progress,
                        strokeWidth: 4,
                        backgroundColor: border,
                        valueColor: AlwaysStoppedAnimation<Color>(fg),
                      ),
                    ),
                    const SizedBox(width: 20),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            '$completedCount / $totalCount Activities',
                            style: TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w700,
                              letterSpacing: -0.2,
                              color: fg,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            totalCount == 0
                                ? 'No activities loaded yet.'
                                : 'Keep going! Practice at your own pace.',
                            style: TextStyle(fontSize: 13, color: textMuted),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 28),

              Text(
                l10n.todaysActivities,
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 0.5,
                  color: textMuted,
                ),
              ),
              const SizedBox(height: 12),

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
                      TextButton(
                          onPressed: _loadActivities, child: const Text('Retry')),
                    ],
                  ),
                )
              else
                Container(
                  decoration: BoxDecoration(
                    color: surface,
                    borderRadius: BorderRadius.circular(22),
                    border: Border.all(color: border, width: 0.5),
                  ),
                  child: Column(
                    children: _activities.asMap().entries.map((entry) {
                      final index = entry.key;
                      final act = entry.value;
                      final isLast = index == _activities.length - 1;
                      final id = act['id'] as int;
                      final done = _completedIds.contains(id);

                      return Column(
                        children: [
                          CupertinoButton(
                            padding: EdgeInsets.zero,
                            onPressed: () => showInterventionDetailDialog(
                              context,
                              act,
                              isCompleted: done,
                              onToggleComplete: () => _toggleCompleted(id),
                            ),
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 16, vertical: 16),
                              child: Row(
                                children: [
                                  Container(
                                    width: 44,
                                    height: 44,
                                    decoration: BoxDecoration(
                                      color: done ? fg : border,
                                      shape: BoxShape.circle,
                                    ),
                                    child: Icon(
                                      CupertinoIcons.book,
                                      color: done ? bg : fg,
                                      size: 20,
                                    ),
                                  ),
                                  const SizedBox(width: 16),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          (act['title'] ?? 'Activity').toString(),
                                          style: TextStyle(
                                            fontSize: 16,
                                            fontWeight:
                                                done ? FontWeight.w500 : FontWeight.w600,
                                            color: done ? textMuted : fg,
                                            decoration: done
                                                ? TextDecoration.lineThrough
                                                : null,
                                          ),
                                        ),
                                        Text(
                                          '${act['category'] ?? 'general'} • ${act['duration_minutes'] ?? 15} min',
                                          style: TextStyle(
                                              fontSize: 12, color: textMuted),
                                        ),
                                      ],
                                    ),
                                  ),
                                  if (done)
                                    Icon(CupertinoIcons.check_mark_circled_solid,
                                        color: fg, size: 24)
                                  else
                                    Icon(CupertinoIcons.chevron_right,
                                        color: textSubtle, size: 18),
                                ],
                              ),
                            ),
                          ),
                          if (!isLast)
                            Padding(
                              padding: const EdgeInsets.only(left: 76),
                              child: Divider(color: border, height: 1, thickness: 0.5),
                            ),
                        ],
                      );
                    }).toList(),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
