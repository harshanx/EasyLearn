import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import '../../../core/theme/app_theme.dart';
import '../../../services/api_service.dart';
import '../../../services/intervention_service.dart';
import 'screening_questionnaire_screen.dart';

class ObservationScreen extends StatefulWidget {
  final bool allowReview;
  final Map<String, dynamic>? initialStudent;

  const ObservationScreen({
    super.key,
    this.allowReview = false,
    this.initialStudent,
  });

  @override
  State<ObservationScreen> createState() => _ObservationScreenState();
}

class _ObservationScreenState extends State<ObservationScreen> {
  final api = ApiService();
  final interventionService = InterventionService();

  List<dynamic> students = [];
  List<dynamic> sessions = [];
  List<dynamic> instruments = [];
  List<dynamic> consents = [];

  Map<String, dynamic>? student;
  Map<String, dynamic>? instrument;
  final answers = <String, String>{};
  int? sessionId;
  String? language;
  bool loading = true;
  bool editing = false;
  String? error;
  static const base = '/api/v1/observations';

  @override
  void initState() {
    super.initState();
    load();
  }

  @override
  void dispose() {
    api.dispose();
    super.dispose();
  }

  bool eligible(dynamic spec) {
    if (spec is Map && spec.containsKey('eligible') && spec['eligible'] is bool) {
      return spec['eligible'] as bool;
    }
    final grades = spec['grades'] as List?;
    if (grades == null) return true;
    final grade = RegExp(r'^(\d+)').firstMatch('${student?['grade']}'.trim());
    return grade != null && grades.contains(int.tryParse(grade.group(1)!));
  }

  bool get _hasGrantedConsent =>
      consents.any((c) => c['consent_status'] == 'granted');

  Future<void> load() async {
    setState(() {
      loading = true;
      error = null;
    });
    try {
      final s = await api.get('/api/v1/students/');
      final i = await api.get('$base/instruments');
      if (!mounted) return;
      setState(() {
        students = s as List;
        instruments = i as List;
        if (instruments.isNotEmpty) {
          instrument = Map<String, dynamic>.from(instruments.first);
        }
      });
      if (widget.initialStudent != null) {
        await selectStudent(Map<String, dynamic>.from(widget.initialStudent!));
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          error = 'Could not load students. Check your sign-in and connection.';
        });
      }
    } finally {
      if (mounted) setState(() => loading = false);
    }
  }

  Future<void> selectStudent(Map<String, dynamic> value) async {
    setState(() {
      student = value;
      loading = true;
      error = null;
    });
    try {
      final sid = value['id'];
      final instResult = await api.get('$base/instruments?student_id=$sid');
      final sessResult = await api.get('$base/sessions?student_id=$sid');
      final consResult = await api.get('$base/consents?student_id=$sid');
      if (!mounted) return;
      setState(() {
        instruments = instResult as List;
        sessions = sessResult as List;
        consents = consResult as List;
        if (instruments.isNotEmpty) {
          final firstEligible = instruments.firstWhere(
            (item) => eligible(item),
            orElse: () => instruments.first,
          );
          instrument = Map<String, dynamic>.from(firstEligible);
        }
      });
    } catch (_) {
      if (mounted) setState(() => error = 'Could not load screening history.');
    } finally {
      if (mounted) setState(() => loading = false);
    }
  }

  bool openForm([Map<String, dynamic>? draft]) {
    if (draft != null &&
        !instruments.any((i) =>
            i['id'] == draft['instrument'] && i['version'] == draft['version'])) {
      setState(() => error = 'This instrument version is unavailable.');
      return false;
    }
    setState(() {
      if (draft != null) {
        final matches = instruments.where((i) =>
            i['id'] == draft['instrument'] && i['version'] == draft['version']);
        instrument = Map<String, dynamic>.from(matches.first);
        language = draft['language'] as String?;
      }
      sessionId = draft?['id'] as int?;
      answers.clear();
      if (draft != null) {
        answers.addAll(Map<String, String>.from(draft['answers'] as Map));
      }
      error = null;
    });
    return true;
  }

  Future<void> recordConsent() async {
    if (student == null) return;
    final guardianCtrl = TextEditingController();
    String lang = language ?? 'English';

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (c) => StatefulBuilder(
        builder: (ctx, setDialog) => AlertDialog(
          title: const Text('Guardian Consent'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text(
                'Confirm parent/guardian consent for structured screening and referral documentation.',
              ),
              const SizedBox(height: 12),
              TextField(
                controller: guardianCtrl,
                decoration: const InputDecoration(labelText: 'Parent / Guardian Name'),
              ),
              const SizedBox(height: 8),
              DropdownButtonFormField<String>(
                initialValue: lang,
                decoration: const InputDecoration(labelText: 'Language'),
                items: const [
                  DropdownMenuItem(value: 'English', child: Text('English')),
                  DropdownMenuItem(value: 'Hindi', child: Text('Hindi')),
                  DropdownMenuItem(value: 'Kannada', child: Text('Kannada')),
                  DropdownMenuItem(value: 'Marathi', child: Text('Marathi')),
                  DropdownMenuItem(value: 'Malayalam', child: Text('Malayalam')),
                ],
                onChanged: (v) {
                  if (v != null) setDialog(() => lang = v);
                },
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(c, false),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(c, true),
              child: const Text('Record Consent'),
            ),
          ],
        ),
      ),
    );

    final guardianName = guardianCtrl.text.trim();
    guardianCtrl.dispose();
    if (confirmed != true || !mounted) return;

    try {
      await api.post('$base/consents', body: {
        'student_id': student!['id'],
        if (guardianName.isNotEmpty) 'guardian_name': guardianName,
        'consent_type': 'screening_observation',
        'consent_status': 'granted',
        'language_of_consent': lang,
      });
      await selectStudent(student!);
    } catch (e) {
      if (mounted) {
        setState(() => error = e.toString().replaceFirst('Exception: ', ''));
      }
    }
  }

  Future<void> review(int id) async {
    final controller = TextEditingController();
    final note = await showDialog<String>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('Record review'),
        content: TextField(
          controller: controller,
          maxLength: 2000,
          maxLines: 4,
          decoration: const InputDecoration(
            labelText: 'Review and referral notes',
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(c),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(c, controller.text.trim()),
            child: const Text('Save review'),
          ),
        ],
      ),
    );
    controller.dispose();
    if (note == null || note.isEmpty || !mounted) return;
    try {
      await api.post('$base/sessions/$id/review', body: {'note': note});
      if (mounted) await selectStudent(student!);
    } catch (_) {
      if (mounted) setState(() => error = 'Could not save the review.');
    }
  }

  Future<void> addNimhansSubtest(int targetSessionId) async {
    final subtestCtrl = TextEditingController(text: 'Graded Reading Passage');
    final eqGradeCtrl = TextEditingController(text: '3');
    final errCtrl = TextEditingController(text: '5');
    final timeCtrl = TextEditingController(text: '120');
    final wordsCtrl = TextEditingController(text: '120');
    String domain = 'reading';

    final saved = await showDialog<bool>(
      context: context,
      builder: (c) => StatefulBuilder(
        builder: (ctx, setDialog) => AlertDialog(
          title: const Text('Add NIMHANS Subtest & Lag'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                DropdownButtonFormField<String>(
                  initialValue: domain,
                  decoration: const InputDecoration(labelText: 'Domain'),
                  items: const [
                    DropdownMenuItem(value: 'reading', child: Text('Reading')),
                    DropdownMenuItem(value: 'writing', child: Text('Spelling / Writing')),
                    DropdownMenuItem(value: 'math', child: Text('Arithmetic')),
                  ],
                  onChanged: (v) {
                    if (v != null) setDialog(() => domain = v);
                  },
                ),
                TextField(
                  controller: subtestCtrl,
                  decoration: const InputDecoration(labelText: 'Subtest Name'),
                ),
                TextField(
                  controller: eqGradeCtrl,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(
                      labelText: 'Achieved Grade Level (e.g. 3)'),
                ),
                TextField(
                  controller: errCtrl,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(labelText: 'Error Count'),
                ),
                TextField(
                  controller: timeCtrl,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(labelText: 'Time Taken (seconds)'),
                ),
                TextField(
                  controller: wordsCtrl,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(
                      labelText: 'Words Read/Written (optional)'),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(c, false),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () async {
                try {
                  await api.post('$base/sessions/$targetSessionId/subtests', body: {
                    'domain': domain,
                    'subtest_name': subtestCtrl.text.trim(),
                    'language_tested': language ?? 'English',
                    'error_count': int.tryParse(errCtrl.text.trim()),
                    'time_taken_seconds': int.tryParse(timeCtrl.text.trim()),
                    'word_count': int.tryParse(wordsCtrl.text.trim()),
                    'equivalent_grade_level': int.tryParse(eqGradeCtrl.text.trim()),
                  });
                  if (c.mounted) Navigator.pop(c, true);
                } catch (e) {
                  if (c.mounted) {
                    ScaffoldMessenger.of(c).showSnackBar(
                      SnackBar(content: Text(e.toString())),
                    );
                  }
                }
              },
              child: const Text('Calculate & Save'),
            ),
          ],
        ),
      ),
    );

    subtestCtrl.dispose();
    eqGradeCtrl.dispose();
    errCtrl.dispose();
    timeCtrl.dispose();
    wordsCtrl.dispose();

    if (saved == true && mounted) {
      await showSessionDetailsDialog(
        Map<String, dynamic>.from(
          sessions.firstWhere((s) => s['id'] == targetSessionId),
        ),
      );
    }
  }

  Future<void> showRecommendationsForSession(Map<String, dynamic> session) async {
    final domains = (session['recommended_domains'] as List?)
            ?.map((e) => '${e}_difficulty')
            .toList() ??
        [];
    if (domains.isEmpty || student == null) return;

    try {
      final recs = await interventionService.getRecommendations(
        studentId: student!['student_id']?.toString(),
        topFeatures: domains,
        riskLevel: (session['referral_status'] ?? 'Moderate').toString(),
      );
      final list = (recs['recommendations'] as List?) ?? [];
      if (!mounted) return;
      await showDialog<void>(
        context: context,
        builder: (c) => AlertDialog(
          title: const Text('Suggested Learning Activities'),
          content: SizedBox(
            width: double.maxFinite,
            child: list.isEmpty
                ? const Text('No matching interventions found for this student age/grade.')
                : ListView(
                    shrinkWrap: true,
                    children: [
                      for (final r in list)
                        ListTile(
                          title: Text('${r['intervention']?['title'] ?? 'Activity'}'),
                          subtitle: Text(
                            '${r['intervention']?['description'] ?? ''}\n${r['reasoning'] ?? ''}',
                          ),
                        ),
                    ],
                  ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(c),
              child: const Text('Close'),
            ),
          ],
        ),
      );
    } catch (e) {
      if (mounted) {
        setState(() => error = e.toString().replaceFirst('Exception: ', ''));
      }
    }
  }

  Future<void> showSessionDetailsDialog(Map<String, dynamic> session) async {
    List<dynamic> subtests = [];
    try {
      subtests = await api.get('$base/sessions/${session['id']}/subtests') as List;
    } catch (_) {}

    if (!mounted) return;
    final summary = (session['score_summary'] as Map?) ?? {};
    final suspected = (summary['suspected_conditions'] as List?) ?? [];
    final urgent = summary['urgent_escalation'] == true;
    final recDomains = (session['recommended_domains'] as List?) ?? [];

    await showDialog<void>(
      context: context,
      builder: (c) => AlertDialog(
        title: Text('Session ${session['id']} · ${session['status']}'),
        content: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text('Instrument: ${session['instrument']}'),
              Text('Referral status: ${session['referral_status']}'),
              if (summary['summary_text'] != null) ...[
                const SizedBox(height: 8),
                Text(
                  '${summary['summary_text']}',
                  style: TextStyle(
                    fontWeight: FontWeight.w700,
                    color: urgent ? Theme.of(context).colorScheme.error : null,
                  ),
                ),
              ],
              if (suspected.isNotEmpty) ...[
                const SizedBox(height: 10),
                const Text('Decoded Conditions:', style: TextStyle(fontWeight: FontWeight.bold)),
                for (final cond in suspected)
                  Text('• ${cond['condition']} (${cond['observed_count']} item(s))'),
              ],
              if (summary['total_score'] != null) ...[
                const SizedBox(height: 10),
                Text('Score: ${summary['total_score']} / ${summary['max_score']}'),
              ],
              if (subtests.isNotEmpty) ...[
                const SizedBox(height: 10),
                const Text('Subtest Lag Calculations:', style: TextStyle(fontWeight: FontWeight.bold)),
                for (final st in subtests)
                  Text(
                    '• ${st['subtest_name']}: Lag=${st['lag_grades'] ?? '-'} grades (${st['flag_status']})${st['words_per_minute'] != null ? ' • ${st['words_per_minute']} WPM' : ''}',
                  ),
              ],
              const SizedBox(height: 10),
              Text('Review Note: ${session['review_note'] ?? 'Pending'}'),
            ],
          ),
        ),
        actions: [
          if (session['instrument'].toString().contains('nimhans'))
            TextButton(
              onPressed: () {
                Navigator.pop(c);
                addNimhansSubtest(session['id'] as int);
              },
              child: const Text('Add Subtest'),
            ),
          if (recDomains.isNotEmpty)
            TextButton(
              onPressed: () {
                Navigator.pop(c);
                showRecommendationsForSession(session);
              },
              child: const Text('Activities'),
            ),
          if (widget.allowReview && session['status'] == 'submitted')
            TextButton(
              onPressed: () {
                Navigator.pop(c);
                review(session['id'] as int);
              },
              child: const Text('Record review'),
            ),
          TextButton(
            onPressed: () => Navigator.pop(c),
            child: const Text('Close'),
          ),
        ],
      ),
    );
  }

  Future<void> save(bool submit) async {
    if (submit && answers.length != (instrument!['items'] as List).length) {
      setState(() => error = 'Answer each question before submitting.');
      return;
    }
    if (submit && instrument?['requires_consent'] == true && !_hasGrantedConsent) {
      setState(() => error = 'Record guardian consent before submitting this instrument.');
      return;
    }
    setState(() {
      loading = true;
      error = null;
    });
    try {
      final body = <String, dynamic>{
        'answers': Map.of(answers),
        'submit': submit,
      };
      if (sessionId == null) {
        body['student_id'] = student!['id'];
        body['instrument'] = instrument!['id'];
        if (language != null) body['language'] = language;
        final result = await api.post('$base/sessions', body: body);
        sessionId = result['id'] as int;
      } else {
        await api.put('$base/sessions/$sessionId', body: body);
      }
      if (!mounted) return;
      editing = false;
      await selectStudent(student!);
    } catch (e) {
      if (mounted) {
        setState(() {
          error = e.toString().replaceFirst('Exception: ', '');
        });
      }
    } finally {
      if (mounted) setState(() => loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final bg = isDark ? AppTheme.darkBackground : const Color(0xFFFFFFFF);
    final surface = isDark ? AppTheme.darkSurface : const Color(0xFFF7F7F9);
    final fg = isDark ? const Color(0xFFFFFFFF) : const Color(0xFF0A0A0A);
    final border = isDark ? AppTheme.darkHairline : const Color(0xFFE5E5EA);
    final textMuted = isDark ? AppTheme.ashGray : const Color(0xFF666666);

    final items = (instrument?['items'] as List?) ?? [];
    final grouped = <String, List<dynamic>>{};
    for (final item in items) {
      final dom = (item['domain'] ?? 'General').toString();
      grouped.putIfAbsent(dom, () => []).add(item);
    }

    return Scaffold(
      backgroundColor: bg,
      appBar: AppBar(
        backgroundColor: bg,
        foregroundColor: fg,
        elevation: 0,
        title: const Text('Screening & Instruments'),
        leading: BackButton(
          onPressed: () {
            if (editing) {
              setState(() {
                editing = false;
                error = null;
              });
            } else if (student != null && widget.initialStudent == null) {
              setState(() {
                student = null;
                error = null;
              });
            } else {
              Navigator.pop(context);
            }
          },
        ),
      ),
      body: loading
          ? const Center(child: CupertinoActivityIndicator())
          : ListView(
              padding: const EdgeInsets.all(20),
              children: [
                if (error != null) ...[
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: surface,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(
                        color: Theme.of(context).colorScheme.error,
                      ),
                    ),
                    child: Text(
                      error!,
                      style: TextStyle(
                        color: Theme.of(context).colorScheme.error,
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                ],
                if (student == null) ...[
                  Text(
                    'Select a student',
                    style: TextStyle(
                      fontSize: 24,
                      fontWeight: FontWeight.bold,
                      color: fg,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Choose an assigned student to run AI, PRASHAST, DALI, or NIMHANS screening.',
                    style: TextStyle(color: textMuted),
                  ),
                  const SizedBox(height: 12),
                  if (students.isEmpty)
                    Text(
                      'No students available. Sign in with an assigned teacher or parent account.',
                      style: TextStyle(color: textMuted),
                    ),
                  for (final s in students)
                    Card(
                      color: surface,
                      elevation: 0,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(16),
                        side: BorderSide(color: border, width: 0.5),
                      ),
                      child: ListTile(
                        title: Text('${s['full_name']}', style: TextStyle(color: fg, fontWeight: FontWeight.w600)),
                        subtitle: Text('${s['student_id']} • Grade ${s['grade'] ?? '-'}', style: TextStyle(color: textMuted)),
                        trailing: Icon(CupertinoIcons.chevron_right, color: textMuted),
                        onTap: () => selectStudent(Map<String, dynamic>.from(s)),
                      ),
                    ),
                  if (error != null)
                    TextButton(onPressed: load, child: const Text('Retry')),
                ] else if (!editing) ...[
                  Text(
                    '${student!['full_name']}',
                    style: TextStyle(
                      fontSize: 24,
                      fontWeight: FontWeight.bold,
                      color: fg,
                    ),
                  ),
                  Text(
                    'ID: ${student!['student_id']} • Grade ${student!['grade'] ?? '-'}',
                    style: TextStyle(color: textMuted),
                  ),
                  const SizedBox(height: 16),

                  // Quick 6-Domain AI Screening Bridge
                  Card(
                    color: fg,
                    elevation: 0,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(18),
                    ),
                    child: ListTile(
                      leading: Icon(CupertinoIcons.sparkles, color: bg),
                      title: Text(
                        '6-Domain AI Screening (XGBoost + SHAP)',
                        style: TextStyle(color: bg, fontWeight: FontWeight.w700),
                      ),
                      subtitle: Text(
                        'Fast risk estimate + SHAP explainability + tailored activities',
                        style: TextStyle(color: bg.withValues(alpha: 0.8), fontSize: 12),
                      ),
                      trailing: Icon(CupertinoIcons.chevron_right, color: bg),
                      onTap: () {
                        Navigator.push(
                          context,
                          CupertinoPageRoute(
                            builder: (_) => ScreeningQuestionnaireScreen(
                              studentId: student!['student_id'].toString(),
                              studentName: student!['full_name'].toString(),
                              grade: student!['grade']?.toString(),
                            ),
                          ),
                        );
                      },
                    ),
                  ),
                  const SizedBox(height: 16),

                  // Guardian Consent Banner
                  Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: surface,
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: border, width: 0.5),
                    ),
                    child: Row(
                      children: [
                        Icon(
                          _hasGrantedConsent
                              ? CupertinoIcons.checkmark_shield_fill
                              : CupertinoIcons.shield,
                          color: fg,
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Text(
                            _hasGrantedConsent
                                ? 'Guardian consent recorded (${consents.length} record)'
                                : 'No guardian consent on file yet (required for Part-2 / DALI / NIMHANS submission)',
                            style: TextStyle(fontSize: 12, color: fg),
                          ),
                        ),
                        TextButton(
                          onPressed: recordConsent,
                          child: Text(_hasGrantedConsent ? 'Update' : 'Record'),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 20),

                  Text(
                    'STANDARDIZED & PREPARATION INSTRUMENTS',
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 1.0,
                      color: textMuted,
                    ),
                  ),
                  const SizedBox(height: 8),

                  RadioGroup<String>(
                    groupValue: instrument?['id'] as String?,
                    onChanged: (value) {
                      if (value == null) return;
                      final match = instruments.firstWhere((item) => item['id'] == value);
                      if (!eligible(match)) return;
                      setState(() {
                        instrument = Map<String, dynamic>.from(match);
                      });
                    },
                    child: Column(
                      children: [
                        for (final i in instruments)
                          Card(
                            color: surface,
                            elevation: 0,
                            margin: const EdgeInsets.only(bottom: 8),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(14),
                              side: BorderSide(color: border, width: 0.5),
                            ),
                            child: RadioListTile<String>(
                              title: Text(
                                '${i['title']}',
                                style: TextStyle(
                                  fontWeight: FontWeight.w600,
                                  color: eligible(i) ? fg : textMuted,
                                ),
                              ),
                              subtitle: Text(
                                '${i['description']}${eligible(i) ? '' : ' · Class not eligible'}',
                                style: TextStyle(fontSize: 12, color: textMuted),
                              ),
                              value: i['id'] as String,
                              enabled: eligible(i),
                            ),
                          ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 12),

                  DropdownButtonFormField<String>(
                    initialValue: language,
                    decoration: const InputDecoration(
                      labelText: 'Language of instruction',
                      border: OutlineInputBorder(),
                    ),
                    items: const [
                      DropdownMenuItem(value: 'English', child: Text('English')),
                      DropdownMenuItem(value: 'Hindi', child: Text('Hindi')),
                      DropdownMenuItem(value: 'Kannada', child: Text('Kannada')),
                      DropdownMenuItem(value: 'Marathi', child: Text('Marathi')),
                      DropdownMenuItem(value: 'Malayalam', child: Text('Malayalam')),
                      DropdownMenuItem(value: 'Other', child: Text('Other')),
                    ],
                    onChanged: (value) => setState(() => language = value),
                  ),
                  const SizedBox(height: 16),

                  FilledButton(
                    onPressed: instrument == null ||
                            !eligible(instrument) ||
                            (language == null && (instrument!['instructions'] != null))
                        ? null
                        : () {
                            openForm();
                            setState(() => editing = true);
                          },
                    child: const Text('Start selected workflow'),
                  ),
                  const SizedBox(height: 24),

                  Text(
                    'PREVIOUS SESSIONS (${sessions.length})',
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 1.0,
                      color: textMuted,
                    ),
                  ),
                  const SizedBox(height: 8),
                  for (final s in sessions)
                    Card(
                      color: surface,
                      elevation: 0,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                        side: BorderSide(color: border, width: 0.5),
                      ),
                      child: ListTile(
                        title: Text(
                          'Session ${s['id']} · ${s['status']} (${s['referral_status'] ?? 'none'})',
                          style: TextStyle(fontWeight: FontWeight.w600, color: fg),
                        ),
                        subtitle: Text(
                          '${s['instrument']} · ${(s['observed_domains'] as List).isEmpty ? 'No flags' : (s['observed_domains'] as List).join(', ')}',
                          style: TextStyle(fontSize: 12, color: textMuted),
                        ),
                        trailing: s['status'] == 'draft'
                            ? const Icon(Icons.edit)
                            : const Icon(CupertinoIcons.chevron_right),
                        onTap: () {
                          if (s['status'] == 'draft') {
                            if (openForm(Map<String, dynamic>.from(s))) {
                              setState(() => editing = true);
                            }
                          } else {
                            showSessionDetailsDialog(Map<String, dynamic>.from(s));
                          }
                        },
                      ),
                    ),
                ] else ...[
                  Text(
                    '${instrument?['title']}',
                    style: TextStyle(
                      fontSize: 22,
                      fontWeight: FontWeight.bold,
                      color: fg,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text('${instrument?['description']}', style: TextStyle(color: textMuted)),
                  if (language != null) ...[
                    const SizedBox(height: 4),
                    Text('Language of instruction: $language', style: TextStyle(fontWeight: FontWeight.w600, color: fg)),
                  ],
                  if (instrument?['instructions'] != null)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 10),
                      child: Text('${instrument?['instructions']}', style: TextStyle(color: fg)),
                    ),
                  const SizedBox(height: 8),
                  Text(
                    '${answers.length} of ${items.length} answered',
                    style: TextStyle(fontWeight: FontWeight.w600, color: fg),
                  ),
                  const SizedBox(height: 6),
                  LinearProgressIndicator(
                    value: items.isEmpty ? 0 : answers.length / items.length,
                  ),
                  const SizedBox(height: 16),

                  for (final entry in grouped.entries) ...[
                    Padding(
                      padding: const EdgeInsets.only(top: 12, bottom: 6),
                      child: Text(
                        entry.key.toUpperCase(),
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                          letterSpacing: 1.0,
                          color: textMuted,
                        ),
                      ),
                    ),
                    for (final item in entry.value)
                      Card(
                        color: surface,
                        elevation: 0,
                        margin: const EdgeInsets.only(bottom: 10),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                          side: BorderSide(color: border, width: 0.5),
                        ),
                        child: Padding(
                          padding: const EdgeInsets.all(14),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  if (item['respondent'] != null)
                                    Text(
                                      '${item['respondent']} · ',
                                      style: Theme.of(context).textTheme.labelMedium,
                                    ),
                                  Text(
                                    'Item ${item['id']}',
                                    style: TextStyle(
                                      fontSize: 11,
                                      fontWeight: FontWeight.w700,
                                      color: textMuted,
                                    ),
                                  ),
                                  if (item['starred'] == true) ...[
                                    const SizedBox(width: 8),
                                    Container(
                                      padding: const EdgeInsets.symmetric(
                                          horizontal: 6, vertical: 2),
                                      decoration: BoxDecoration(
                                        color: Theme.of(context).colorScheme.error,
                                        borderRadius: BorderRadius.circular(6),
                                      ),
                                      child: const Text(
                                        'PRIORITY *',
                                        style: TextStyle(
                                          fontSize: 9,
                                          fontWeight: FontWeight.bold,
                                          color: Colors.white,
                                        ),
                                      ),
                                    ),
                                  ],
                                ],
                              ),
                              const SizedBox(height: 6),
                              Text(
                                '${item['text']}',
                                style: TextStyle(fontSize: 14, color: fg),
                              ),
                              const SizedBox(height: 10),
                              Wrap(
                                spacing: 8,
                                children: [
                                  for (final option
                                      in (instrument?['options'] as List? ?? []))
                                    ChoiceChip(
                                      label: Text(
                                        option.toString().replaceAll('_', ' '),
                                      ),
                                      selected: answers[item['id']] == option,
                                      onSelected: (_) => setState(
                                        () => answers[item['id'] as String] =
                                            option.toString(),
                                      ),
                                    ),
                                ],
                              ),
                            ],
                          ),
                        ),
                      ),
                  ],
                  const SizedBox(height: 20),
                  OutlinedButton(
                    onPressed: () => save(false),
                    child: const Text('Save draft'),
                  ),
                  const SizedBox(height: 8),
                  FilledButton(
                    onPressed: () => save(true),
                    child: const Text('Submit record'),
                  ),
                ],
              ],
            ),
    );
  }
}
