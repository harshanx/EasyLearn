import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/theme/app_theme.dart';
import '../../../localization/app_localizations.dart';
import '../../../providers/settings_provider.dart';
import '../../../services/auth_service.dart';
import '../../../services/screening_service.dart';
import '../../../services/student_service.dart';
import '../../../shared/widgets/clinical_widgets.dart';
import '../../screening/screens/observation_screen.dart';

class TeacherDashboard extends ConsumerStatefulWidget {
  const TeacherDashboard({super.key});

  @override
  ConsumerState<TeacherDashboard> createState() => _TeacherDashboardState();
}

class _TeacherDashboardState extends ConsumerState<TeacherDashboard> {
  final _studentService = StudentService();
  final _screeningService = ScreeningService();
  final _authService = AuthService();
  final _searchController = TextEditingController();

  String _selectedFilter = 'all';
  String _searchQuery = '';
  bool _isLoading = true;
  String? _error;
  List<Map<String, dynamic>> _students = [];

  @override
  void initState() {
    super.initState();
    _loadDashboardData();
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _loadDashboardData() async {
    setState(() {
      _isLoading = true;
      _error = null;
    });

    try {
      final students = await _studentService.getStudents();
      final screenings = await _screeningService.getScreenings();

      final latestByStudentDbId = <int, Map<String, dynamic>>{};
      for (final s in screenings) {
        final sid = s['student_id'];
        if (sid is int) {
          final existing = latestByStudentDbId[sid];
          if (existing == null || ((s['id'] as int? ?? 0) > (existing['id'] as int? ?? 0))) {
            latestByStudentDbId[sid] = s;
          }
        }
      }

      final enriched = students.map((st) {
        final dbId = st['id'] as int?;
        final latest = dbId != null ? latestByStudentDbId[dbId] : null;
        final risk = (latest?['risk_level'] ?? 'Pending').toString();
        final normRisk = risk.toLowerCase();
        final category = (normRisk == 'elevated')
            ? 'elevated'
            : (normRisk == 'moderate' || normRisk == 'mild')
                ? 'moderate'
                : (latest == null)
                    ? 'pending'
                    : 'none';

        return {
          ...st,
          'riskLevel': risk,
          'category': category,
          'hasScreening': latest != null,
        };
      }).toList();

      if (mounted) {
        setState(() {
          _students = enriched;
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

  Future<void> _logout() async {
    await _authService.signOut();
    await ref.read(settingsProvider.notifier).setLoggedInRole(null);
    if (mounted) {
      Navigator.pushReplacementNamed(context, '/login');
    }
  }

  Future<void> _openAddStudentDialog() async {
    final idCtrl = TextEditingController();
    final nameCtrl = TextEditingController();
    final ageCtrl = TextEditingController(text: '9');
    final gradeCtrl = TextEditingController(text: '4');
    final schoolCtrl = TextEditingController();

    final created = await showDialog<bool>(
      context: context,
      builder: (dialogCtx) => AlertDialog(
        title: const Text('Assign Student'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: idCtrl,
                decoration: const InputDecoration(labelText: 'Student ID (e.g. STU004)'),
              ),
              TextField(
                controller: nameCtrl,
                decoration: const InputDecoration(labelText: 'Full Name'),
              ),
              TextField(
                controller: ageCtrl,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(labelText: 'Age'),
              ),
              TextField(
                controller: gradeCtrl,
                decoration: const InputDecoration(labelText: 'Class / Grade'),
              ),
              TextField(
                controller: schoolCtrl,
                decoration: const InputDecoration(labelText: 'School (optional)'),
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
                await _studentService.createStudent(
                  studentId: sid,
                  fullName: name,
                  age: int.tryParse(ageCtrl.text.trim()),
                  grade: gradeCtrl.text.trim().isEmpty ? null : gradeCtrl.text.trim(),
                  school: schoolCtrl.text.trim().isEmpty ? null : schoolCtrl.text.trim(),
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
            child: const Text('Save'),
          ),
        ],
      ),
    );

    idCtrl.dispose();
    nameCtrl.dispose();
    ageCtrl.dispose();
    gradeCtrl.dispose();
    schoolCtrl.dispose();

    if (created == true) {
      await _loadDashboardData();
    }
  }

  Future<void> _openScreeningForStudent(Map<String, dynamic> student) async {
    await Navigator.push(
      context,
      CupertinoPageRoute(
        builder: (_) => ObservationScreen(initialStudent: student),
      ),
    );
    await _loadDashboardData();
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

    final screenedCount = _students.where((s) => s['hasScreening'] == true).length;
    final elevatedCount = _students.where((s) => s['category'] == 'elevated').length;
    final moderateCount = _students.where((s) => s['category'] == 'moderate').length;
    final pendingCount = _students.where((s) => s['category'] == 'pending').length;

    final filteredList = _students.where((student) {
      final name = (student['full_name'] ?? '').toString().toLowerCase();
      final extId = (student['student_id'] ?? '').toString().toLowerCase();
      final matchesSearch = name.contains(_searchQuery.toLowerCase()) ||
          extId.contains(_searchQuery.toLowerCase());
      if (!matchesSearch) return false;
      if (_selectedFilter == 'all') return true;
      return student['category'] == _selectedFilter;
    }).toList();

    return Scaffold(
      backgroundColor: bg,
      appBar: CupertinoNavigationBar(
        backgroundColor: bg.withValues(alpha: 0.9),
        border: Border(bottom: BorderSide(color: border, width: 0.5)),
        middle: Text(
          l10n.teacher.toUpperCase(),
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
              onPressed: _openAddStudentDialog,
              child: Icon(CupertinoIcons.person_add, color: fg, size: 22),
            ),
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
          onRefresh: _loadDashboardData,
          child: ListView(
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        l10n.myStudents.toUpperCase(),
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                          letterSpacing: 1.2,
                          color: textMuted,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        '${_students.length} Assigned Learners',
                        style: TextStyle(fontSize: 13, color: textMuted),
                      ),
                    ],
                  ),
                  CupertinoButton(
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                    color: surface,
                    borderRadius: BorderRadius.circular(9999),
                    minimumSize: Size.zero,
                    onPressed: _openAddStudentDialog,
                    child: Text(
                      l10n.addStudent,
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color: fg,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 20),

              Row(
                children: [
                  _metricBox(
                    'Screened',
                    '$screenedCount/${_students.length}',
                    'Completed',
                    surface,
                    border,
                    textMuted,
                    fg,
                  ),
                  const SizedBox(width: 8),
                  _metricBox(
                    'Priority',
                    '$elevatedCount',
                    'Elevated',
                    surface,
                    border,
                    textMuted,
                    fg,
                    isAlert: elevatedCount > 0,
                  ),
                  const SizedBox(width: 8),
                  _metricBox(
                    'Pending',
                    '$pendingCount',
                    'Not Screened',
                    surface,
                    border,
                    textMuted,
                    fg,
                  ),
                ],
              ),
              const SizedBox(height: 20),

              Container(
                decoration: BoxDecoration(
                  color: surface,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: border, width: 0.5),
                ),
                child: TextField(
                  controller: _searchController,
                  onChanged: (val) => setState(() => _searchQuery = val),
                  style: TextStyle(fontSize: 14, color: fg),
                  decoration: InputDecoration(
                    hintText: l10n.searchStudent,
                    hintStyle: TextStyle(fontSize: 14, color: textSubtle),
                    prefixIcon: Icon(CupertinoIcons.search, size: 18, color: textMuted),
                    border: InputBorder.none,
                    enabledBorder: InputBorder.none,
                    focusedBorder: InputBorder.none,
                    contentPadding:
                        const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                  ),
                ),
              ),
              const SizedBox(height: 16),

              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                physics: const BouncingScrollPhysics(),
                child: Row(
                  children: [
                    _filterChip('all', 'All (${_students.length})', surface, fg, bg, border),
                    const SizedBox(width: 8),
                    _filterChip('elevated', 'Elevated ($elevatedCount)', surface, fg, bg, border),
                    const SizedBox(width: 8),
                    _filterChip('moderate', 'Moderate/Mild ($moderateCount)', surface, fg, bg, border),
                    const SizedBox(width: 8),
                    _filterChip('pending', 'Pending ($pendingCount)', surface, fg, bg, border),
                  ],
                ),
              ),
              const SizedBox(height: 24),

              Text(
                l10n.studentList.toUpperCase(),
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 1.0,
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
                        onPressed: _loadDashboardData,
                        child: const Text('Retry'),
                      ),
                    ],
                  ),
                )
              else if (filteredList.isEmpty)
                Container(
                  padding: const EdgeInsets.all(20),
                  decoration: BoxDecoration(
                    color: surface,
                    borderRadius: BorderRadius.circular(22),
                    border: Border.all(color: border, width: 0.5),
                  ),
                  child: Text(
                    'No assigned students found. Tap "+ Add Student" to create a student profile.',
                    style: TextStyle(fontSize: 13, color: textMuted),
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
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: filteredList.asMap().entries.map((entry) {
                      final index = entry.key;
                      final student = entry.value;
                      final isLast = index == filteredList.length - 1;
                      final fullName = (student['full_name'] ?? 'Student').toString();
                      final initials = fullName
                          .trim()
                          .split(RegExp(r'\s+'))
                          .where((e) => e.isNotEmpty)
                          .map((e) => e[0])
                          .take(2)
                          .join()
                          .toUpperCase();

                      return Column(
                        children: [
                          CupertinoButton(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 16, vertical: 14),
                            onPressed: () => _openScreeningForStudent(student),
                            child: Row(
                              children: [
                                Container(
                                  width: 36,
                                  height: 36,
                                  decoration: BoxDecoration(
                                    color: border,
                                    shape: BoxShape.circle,
                                  ),
                                  child: Center(
                                    child: Text(
                                      initials.isEmpty ? 'ST' : initials,
                                      style: TextStyle(
                                        fontSize: 12,
                                        fontWeight: FontWeight.w700,
                                        color: fg,
                                      ),
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Row(
                                        children: [
                                          Flexible(
                                            child: Text(
                                              fullName,
                                              overflow: TextOverflow.ellipsis,
                                              style: TextStyle(
                                                fontSize: 15,
                                                fontWeight: FontWeight.w600,
                                                color: fg,
                                              ),
                                            ),
                                          ),
                                          const SizedBox(width: 6),
                                          Text(
                                            '${student['student_id']} • Gr ${student['grade'] ?? '-'}',
                                            style: TextStyle(
                                              fontSize: 11,
                                              color: textMuted,
                                            ),
                                          ),
                                        ],
                                      ),
                                      const SizedBox(height: 4),
                                      MonochromeRiskBadge(
                                        riskLevel: student['riskLevel'].toString(),
                                        isDark: isDark,
                                      ),
                                    ],
                                  ),
                                ),
                                Icon(CupertinoIcons.chevron_right,
                                    size: 16, color: textSubtle),
                              ],
                            ),
                          ),
                          if (!isLast)
                            Padding(
                              padding: const EdgeInsets.only(left: 64),
                              child: Divider(color: border, height: 1, thickness: 0.5),
                            ),
                        ],
                      );
                    }).toList(),
                  ),
                ),

              const SizedBox(height: 28),

              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: surface,
                  borderRadius: BorderRadius.circular(22),
                  border: Border.all(color: border, width: 0.5),
                ),
                child: Row(
                  children: [
                    Container(
                      width: 40,
                      height: 40,
                      decoration: BoxDecoration(
                        color: border,
                        shape: BoxShape.circle,
                      ),
                      child: Icon(
                        CupertinoIcons.doc_checkmark,
                        size: 20,
                        color: fg,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Observation & Intake Forms',
                            style: TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w700,
                              color: fg,
                            ),
                          ),
                          Text(
                            'Record structured classroom observations',
                            style: TextStyle(
                              fontSize: 12,
                              color: textMuted,
                            ),
                          ),
                        ],
                      ),
                    ),
                    CupertinoButton(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 16, vertical: 10),
                      color: fg,
                      borderRadius: BorderRadius.circular(9999),
                      minimumSize: Size.zero,
                      onPressed: () => Navigator.push(
                        context,
                        CupertinoPageRoute(
                            builder: (_) => const ObservationScreen()),
                      ),
                      child: Text(
                        'Start Screen',
                        style: TextStyle(
                            fontSize: 12, fontWeight: FontWeight.w700, color: bg),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _metricBox(String label, String value, String sub, Color surface,
      Color border, Color textMuted, Color fg,
      {bool isAlert = false}) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: surface,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: border, width: 0.5),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              label.toUpperCase(),
              style: TextStyle(
                fontSize: 10,
                fontWeight: FontWeight.w700,
                color: textMuted,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              value,
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w700,
                color: fg,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              sub,
              style: TextStyle(
                fontSize: 10,
                color: isAlert ? fg : textMuted,
                fontWeight: isAlert ? FontWeight.w700 : FontWeight.w400,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _filterChip(String filterKey, String label, Color surface, Color fg,
      Color bg, Color border) {
    final isSelected = _selectedFilter == filterKey;
    return GestureDetector(
      onTap: () => setState(() => _selectedFilter = filterKey),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
        decoration: BoxDecoration(
          color: isSelected ? fg : surface,
          borderRadius: BorderRadius.circular(9999),
          border: Border.all(
            color: isSelected ? fg : border,
            width: 0.5,
          ),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w600,
            color: isSelected ? bg : fg,
          ),
        ),
      ),
    );
  }
}
