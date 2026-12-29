import 'dart:convert';
import 'dart:typed_data';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';
import '../../../core/theme/app_theme.dart';
import '../../../localization/app_localizations.dart';
import '../../../services/intervention_service.dart';
import '../../../services/screening_service.dart';
import '../../../shared/widgets/clinical_widgets.dart';

enum _XaiMode { shap, lime, compare }

class ScreeningResultScreen extends StatefulWidget {
  final String studentName;
  final String studentId;
  final Map<String, dynamic> result;
  final Map<String, double> scores;
  final List<String> clinicalTags;

  const ScreeningResultScreen({
    super.key,
    required this.studentName,
    required this.studentId,
    required this.result,
    required this.scores,
    this.clinicalTags = const [],
  });

  /// Build an offline A4 PDF screening summary report for export or print.
  static Future<Uint8List> buildPdfBytes({
    required String studentName,
    required String studentId,
    required String riskLevel,
    required double probability,
    required Map<String, double> classProbabilities,
    required Map<String, double> domainScores,
    required Map<String, double> shapValues,
    required Map<String, double> limeValues,
    required List<String> clinicalTags,
    required List<dynamic> recommendations,
    required String disclaimer,
    String? modelVersion,
  }) async {
    final doc = pw.Document();
    final now = DateTime.now().toIso8601String().split('T').first;
    final safeDisclaimer = RegExp(r'^[\x20-\x7E\r\n]+$').hasMatch(disclaimer)
        ? disclaimer
        : 'This screening result is not a medical diagnosis. It identifies learning-related patterns that may benefit from further educational assessment or professional evaluation.';

    String prettyFeat(String raw) => raw
        .replaceAll('_', ' ')
        .replaceAll('difficulty', '')
        .trim()
        .toUpperCase();

    final sortedShap = shapValues.entries.toList()
      ..sort((a, b) => b.value.abs().compareTo(a.value.abs()));
    final topShap = sortedShap.take(6).toList();

    doc.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.all(28),
        build: (context) => [
          pw.Header(
            level: 0,
            child: pw.Row(
              mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
              children: [
                pw.Column(
                  crossAxisAlignment: pw.CrossAxisAlignment.start,
                  children: [
                    pw.Text(
                      'EasyLearn Screening & Explainability Report',
                      style: pw.TextStyle(
                        fontSize: 18,
                        fontWeight: pw.FontWeight.bold,
                      ),
                    ),
                    pw.SizedBox(height: 2),
                    pw.Text(
                      'Generated: $now${modelVersion != null ? '  |  Model v$modelVersion' : ''}',
                      style: const pw.TextStyle(fontSize: 9, color: PdfColors.grey700),
                    ),
                  ],
                ),
                pw.Container(
                  padding: const pw.EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                  decoration: pw.BoxDecoration(
                    border: pw.Border.all(color: PdfColors.black, width: 1),
                    borderRadius: pw.BorderRadius.circular(4),
                  ),
                  child: pw.Text(
                    'INDICATOR: ${riskLevel.toUpperCase()}',
                    style: pw.TextStyle(fontSize: 10, fontWeight: pw.FontWeight.bold),
                  ),
                ),
              ],
            ),
          ),
          pw.SizedBox(height: 10),
          pw.Container(
            padding: const pw.EdgeInsets.all(12),
            decoration: pw.BoxDecoration(
              color: PdfColors.grey100,
              borderRadius: pw.BorderRadius.circular(6),
            ),
            child: pw.Column(
              crossAxisAlignment: pw.CrossAxisAlignment.start,
              children: [
                pw.Text('Student: $studentName (ID: $studentId)',
                    style: pw.TextStyle(fontWeight: pw.FontWeight.bold, fontSize: 12)),
                pw.SizedBox(height: 4),
                pw.Text(
                  'Screening Indicator: $riskLevel (${(probability * 100).toStringAsFixed(1)}% model confidence)',
                  style: const pw.TextStyle(fontSize: 10),
                ),
                if (clinicalTags.isNotEmpty) ...[
                  pw.SizedBox(height: 4),
                  pw.Text(
                    'Observed Signs: ${clinicalTags.join(', ')}',
                    style: const pw.TextStyle(fontSize: 10, color: PdfColors.grey800),
                  ),
                ],
              ],
            ),
          ),
          pw.SizedBox(height: 14),
          pw.Text('Class Probability Distribution',
              style: pw.TextStyle(fontSize: 12, fontWeight: pw.FontWeight.bold)),
          pw.SizedBox(height: 6),
          pw.TableHelper.fromTextArray(
            headers: const ['Tier', 'Model Probability'],
            data: ['None', 'Mild', 'Moderate', 'Elevated']
                .map((k) => [k, '${((classProbabilities[k] ?? 0.0) * 100).toStringAsFixed(1)}%'])
                .toList(),
            headerStyle: pw.TextStyle(fontWeight: pw.FontWeight.bold, fontSize: 9),
            cellStyle: const pw.TextStyle(fontSize: 9),
            cellPadding: const pw.EdgeInsets.all(5),
          ),
          if (domainScores.isNotEmpty) ...[
            pw.SizedBox(height: 14),
            pw.Text('Domain Ratings (1-5 Scale)',
                style: pw.TextStyle(fontSize: 12, fontWeight: pw.FontWeight.bold)),
            pw.SizedBox(height: 6),
            pw.TableHelper.fromTextArray(
              headers: const ['Cognitive Domain', 'Submitted Score'],
              data: domainScores.entries
                  .map((e) => [prettyFeat(e.key), e.value.toStringAsFixed(1)])
                  .toList(),
              headerStyle: pw.TextStyle(fontWeight: pw.FontWeight.bold, fontSize: 9),
              cellStyle: const pw.TextStyle(fontSize: 9),
              cellPadding: const pw.EdgeInsets.all(5),
            ),
          ],
          if (topShap.isNotEmpty || limeValues.isNotEmpty) ...[
            pw.SizedBox(height: 14),
            pw.Text('Local Explainability (SHAP vs LIME)',
                style: pw.TextStyle(fontSize: 12, fontWeight: pw.FontWeight.bold)),
            pw.SizedBox(height: 6),
            pw.TableHelper.fromTextArray(
              headers: const ['Feature', 'TreeSHAP', 'LIME Weight'],
              data: topShap.map((e) {
                final limeVal = limeValues[e.key];
                final s = '${e.value >= 0 ? '+' : ''}${e.value.toStringAsFixed(3)}';
                final l = limeVal != null
                    ? '${limeVal >= 0 ? '+' : ''}${limeVal.toStringAsFixed(3)}'
                    : 'N/A';
                return [prettyFeat(e.key), s, l];
              }).toList(),
              headerStyle: pw.TextStyle(fontWeight: pw.FontWeight.bold, fontSize: 9),
              cellStyle: const pw.TextStyle(fontSize: 9),
              cellPadding: const pw.EdgeInsets.all(5),
            ),
          ],
          if (recommendations.isNotEmpty) ...[
            pw.SizedBox(height: 14),
            pw.Text('Recommended Learning Support Activities',
                style: pw.TextStyle(fontSize: 12, fontWeight: pw.FontWeight.bold)),
            pw.SizedBox(height: 6),
            ...recommendations.take(6).map((rec) {
              final item = rec is Map ? (rec['intervention'] ?? rec) : {};
              final title = (item['title'] ?? 'Learning Activity').toString();
              final desc = (item['description'] ?? '').toString();
              return pw.Padding(
                padding: const pw.EdgeInsets.only(bottom: 4),
                child: pw.Bullet(
                  text: '$title: $desc',
                  style: const pw.TextStyle(fontSize: 9),
                ),
              );
            }),
          ],
          pw.SizedBox(height: 16),
          pw.Container(
            padding: const pw.EdgeInsets.all(10),
            decoration: pw.BoxDecoration(
              border: pw.Border.all(color: PdfColors.grey600, width: 0.6),
              borderRadius: pw.BorderRadius.circular(4),
            ),
            child: pw.Text(
              'NON-DIAGNOSTIC DISCLAIMER: $safeDisclaimer',
              style: const pw.TextStyle(fontSize: 8.5, color: PdfColors.grey800),
            ),
          ),
        ],
      ),
    );
    return doc.save();
  }

  @override
  State<ScreeningResultScreen> createState() => _ScreeningResultScreenState();
}

class _ScreeningResultScreenState extends State<ScreeningResultScreen> {
  List<dynamic> _recommendations = [];
  bool _isLoadingInterventions = false;
  _XaiMode _xaiMode = _XaiMode.shap;
  Map<String, dynamic>? _modelInfo;
  bool _showBenchmarkCard = false;

  @override
  void initState() {
    super.initState();
    _fetchRecommendations();
    _fetchModelInfo();
  }

  Future<void> _fetchModelInfo() async {
    try {
      final info = await ScreeningService().getModelInfo();
      if (mounted && info.isNotEmpty) {
        setState(() => _modelInfo = info);
      }
    } catch (_) {}
  }

  Future<void> _fetchRecommendations() async {
    final topFeats = _topFeatures;
    if (topFeats.isEmpty) return;

    setState(() => _isLoadingInterventions = true);
    try {
      final service = InterventionService();
      final recsMap = await service.getRecommendations(
        studentId: widget.studentId,
        topFeatures: topFeats,
        riskLevel: _riskLevel,
      );
      final recs = (recsMap['recommendations'] as List?) ?? [];
      if (mounted) {
        setState(() {
          _recommendations = recs;
          _isLoadingInterventions = false;
        });
      }
    } catch (_) {
      if (mounted) setState(() => _isLoadingInterventions = false);
    }
  }

  String get _riskLevel =>
      (widget.result['risk_level'] ?? 'Moderate').toString();

  double get _probability =>
      (widget.result['model_probability'] as num?)?.toDouble() ?? 0.85;

  Map<String, double> _parseFloatMap(dynamic raw) {
    if (raw == null) return {};
    Map<String, dynamic> map;
    if (raw is String) {
      try {
        map = json.decode(raw) as Map<String, dynamic>;
      } catch (_) {
        return {};
      }
    } else if (raw is Map) {
      map = raw.cast<String, dynamic>();
    } else {
      return {};
    }
    return map.map((k, v) => MapEntry(k, (v as num?)?.toDouble() ?? 0.0));
  }

  Map<String, double> get _shapValues =>
      _parseFloatMap(widget.result['shap_explanation'] ?? widget.result['shap_values']);

  Map<String, double> get _limeValues =>
      _parseFloatMap(widget.result['lime_explanation']);

  Map<String, double> get _domainScores {
    if (widget.scores.isNotEmpty) return widget.scores;
    return _parseFloatMap(widget.result['features_data']);
  }

  List<String> get _clinicalTags {
    if (widget.clinicalTags.isNotEmpty) return widget.clinicalTags;
    final raw = widget.result['clinical_tags'];
    if (raw is List) return raw.map((e) => e.toString()).toList();
    return const [];
  }

  Map<String, double> get _classProbabilities {
    final parsed = _parseFloatMap(widget.result['class_probabilities']);
    if (parsed.isEmpty) {
      return {'None': 0.05, 'Mild': 0.12, 'Moderate': 0.18, 'Elevated': 0.65};
    }
    return parsed;
  }

  List<String> get _topFeatures {
    final raw = widget.result['top_features'];
    if (raw is List) {
      return raw.map((e) => e.toString()).toList();
    }
    final sorted = _shapValues.entries.toList()
      ..sort((a, b) => b.value.abs().compareTo(a.value.abs()));
    return sorted.take(3).map((e) => e.key).toList();
  }

  Future<void> _exportPdfReport(AppLocalizations l10n, Color fg) async {
    try {
      final bytes = await ScreeningResultScreen.buildPdfBytes(
        studentName: widget.studentName,
        studentId: widget.studentId,
        riskLevel: _riskLevel,
        probability: _probability,
        classProbabilities: _classProbabilities,
        domainScores: _domainScores,
        shapValues: _shapValues,
        limeValues: _limeValues,
        clinicalTags: _clinicalTags,
        recommendations: _recommendations,
        disclaimer: l10n.medicalDisclaimer,
        modelVersion: widget.result['model_version']?.toString(),
      );
      if (!mounted) return;

      final safeId = widget.studentId.replaceAll(RegExp(r'[^A-Za-z0-9_-]'), '_');
      final filename = 'EasyLearn_Report_$safeId.pdf';

      await showCupertinoModalPopup<void>(
        context: context,
        builder: (sheetCtx) => CupertinoActionSheet(
          title: Text(l10n.exportPdfReport),
          message: Text('${widget.studentName} (${widget.studentId})'),
          actions: [
            CupertinoActionSheetAction(
              onPressed: () async {
                Navigator.pop(sheetCtx);
                await Printing.layoutPdf(
                  onLayout: (_) async => bytes,
                  name: filename,
                );
              },
              child: Text(l10n.saveOrPrintPdf),
            ),
            CupertinoActionSheetAction(
              onPressed: () async {
                Navigator.pop(sheetCtx);
                await Printing.sharePdf(bytes: bytes, filename: filename);
              },
              child: Text(l10n.sharePdfFile),
            ),
          ],
          cancelButton: CupertinoActionSheetAction(
            isDestructiveAction: true,
            onPressed: () => Navigator.pop(sheetCtx),
            child: Text(l10n.doneText),
          ),
        ),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('PDF export failed: $e'),
          backgroundColor: fg,
          behavior: SnackBarBehavior.floating,
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final shap = _shapValues;
    final lime = _limeValues;
    final tags = _clinicalTags;
    final classProbs = _classProbabilities;
    final isDark = Theme.of(context).brightness == Brightness.dark;

    final bg = isDark ? AppTheme.darkBackground : const Color(0xFFFFFFFF);
    final surface = isDark ? AppTheme.darkSurface : const Color(0xFFF7F7F9);
    final fg = isDark ? const Color(0xFFFFFFFF) : const Color(0xFF0A0A0A);
    final border = isDark ? AppTheme.darkHairline : const Color(0xFFE5E5EA);
    final textMuted = isDark ? AppTheme.ashGray : const Color(0xFF666666);
    final textSubtle = isDark ? AppTheme.slateGray : const Color(0xFFA1A1A6);

    return Scaffold(
      backgroundColor: bg,
      appBar: CupertinoNavigationBar(
        backgroundColor: bg.withValues(alpha: 0.9),
        border: Border(bottom: BorderSide(color: border, width: 0.5)),
        leading: CupertinoButton(
          padding: EdgeInsets.zero,
          child: Icon(CupertinoIcons.back, color: fg),
          onPressed: () => Navigator.of(context).pop(),
        ),
        middle: Text(
          l10n.screeningRisk.toUpperCase(),
          style: TextStyle(
            fontWeight: FontWeight.bold,
            fontSize: 13,
            letterSpacing: 0.5,
            color: fg,
          ),
        ),
        trailing: CupertinoButton(
          padding: EdgeInsets.zero,
          child: Icon(CupertinoIcons.share, color: fg, size: 20),
          onPressed: () => _exportPdfReport(l10n, fg),
        ),
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
          children: [
            // Top Context Header
            Text(
              'COGNITIVE DIAGNOSTICS & XAI AUDIT',
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w700,
                letterSpacing: 1.2,
                color: textMuted,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              l10n.generateReport,
              style: TextStyle(
                fontSize: 26,
                fontWeight: FontWeight.w700,
                letterSpacing: -0.5,
                color: fg,
              ),
            ),
            const SizedBox(height: 16),

            // Hero Student Risk Card
            Container(
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                color: surface,
                borderRadius: BorderRadius.circular(22),
                border: Border.all(color: border, width: 0.5),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            widget.studentName,
                            style: TextStyle(
                              fontSize: 20,
                              fontWeight: FontWeight.w700,
                              color: fg,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            'Standard 4-B • Screened ${DateTime.now().year}',
                            style: TextStyle(
                              fontSize: 13,
                              color: textMuted,
                            ),
                          ),
                        ],
                      ),
                      Container(
                        padding: const EdgeInsets.all(8),
                        decoration: BoxDecoration(
                          color: border,
                          shape: BoxShape.circle,
                        ),
                        child: Icon(
                          CupertinoIcons.checkmark_shield_fill,
                          size: 20,
                          color: fg,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  Row(
                    children: [
                      MonochromeRiskBadge(riskLevel: _riskLevel, isDark: isDark),
                      const SizedBox(width: 12),
                      Text(
                        '${(_probability * 100).toStringAsFixed(1)}% Confidence',
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                          color: textMuted,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),

            // Class Probabilities Segmented Bar Card
            Container(
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                color: surface,
                borderRadius: BorderRadius.circular(22),
                border: Border.all(color: border, width: 0.5),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'PREDICTED RISK PROBABILITY DISTRIBUTION',
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 1.0,
                      color: textMuted,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Cohort Model Classification',
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w600,
                      color: fg,
                    ),
                  ),
                  const SizedBox(height: 14),

                  // Horizontal Segmented Probability Bar
                  ClipRRect(
                    borderRadius: BorderRadius.circular(9999),
                    child: Container(
                      height: 28,
                      color: border,
                      child: Row(
                        children: [
                          _probSegment(classProbs['None'] ?? 0.05, isDark ? const Color(0xFF111111) : const Color(0xFFFFFFFF), isDark ? const Color(0xFFFFFFFF) : const Color(0xFF0A0A0A), 'None'),
                          _probSegment(classProbs['Mild'] ?? 0.12, isDark ? const Color(0xFF333333) : const Color(0xFFE5E5EA), isDark ? const Color(0xFFFFFFFF) : const Color(0xFF0A0A0A), 'Mild'),
                          _probSegment(classProbs['Moderate'] ?? 0.18, isDark ? const Color(0xFF666666) : const Color(0xFF666666), const Color(0xFFFFFFFF), 'Mod'),
                          _probSegment(classProbs['Elevated'] ?? 0.65, isDark ? const Color(0xFFFFFFFF) : const Color(0xFF0A0A0A), isDark ? const Color(0xFF111111) : const Color(0xFFFFFFFF), 'Elevated'),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 14),

                  // Legend Ticks
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceAround,
                    children: [
                      _legendTick('None', classProbs['None'] ?? 0.05, textMuted, fg),
                      _legendTick('Mild', classProbs['Mild'] ?? 0.12, textMuted, fg),
                      _legendTick('Moderate', classProbs['Moderate'] ?? 0.18, textMuted, fg),
                      _legendTick('Elevated', classProbs['Elevated'] ?? 0.65, textMuted, fg),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),

            // SHAP & LIME Feature Attribution Analysis
            if (shap.isNotEmpty || lime.isNotEmpty) ...[
              Container(
                padding: const EdgeInsets.all(20),
                decoration: BoxDecoration(
                  color: surface,
                  borderRadius: BorderRadius.circular(22),
                  border: Border.all(color: border, width: 0.5),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Expanded(
                          child: Text(
                            l10n.areasOfDifficulty.toUpperCase(),
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w700,
                              letterSpacing: 1.0,
                              color: textMuted,
                            ),
                          ),
                        ),
                        Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            _xaiSwitchChip('SHAP', _XaiMode.shap, fg, bg, border, textMuted),
                            const SizedBox(width: 6),
                            _xaiSwitchChip('LIME', _XaiMode.lime, fg, bg, border, textMuted),
                            const SizedBox(width: 6),
                            _xaiSwitchChip(l10n.explainabilityCompare, _XaiMode.compare, fg, bg, border, textMuted),
                          ],
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    Text(
                      _xaiMode == _XaiMode.compare
                          ? 'Comparing global-consistent TreeSHAP against local perturbation LIME weights.'
                          : 'Rightward bars amplify risk priority; leftward indicates lower contribution.',
                      style: TextStyle(fontSize: 12, color: textMuted),
                    ),
                    const SizedBox(height: 16),

                    if (_xaiMode == _XaiMode.shap)
                      ..._buildContributionBars(shap, 'SHAP', fg, textMuted, border, textSubtle)
                    else if (_xaiMode == _XaiMode.lime)
                      if (lime.isEmpty)
                        Text(
                          'LIME perturbation weights are generated on live model runs.',
                          style: TextStyle(fontSize: 12, color: textMuted),
                        )
                      else
                        ..._buildContributionBars(lime, 'LIME', fg, textMuted, border, textSubtle)
                    else
                      ..._buildCompareContributionRows(shap, lime, fg, textMuted, border),
                  ],
                ),
              ),
              const SizedBox(height: 16),
            ],

            if (tags.isNotEmpty) ...[
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: surface,
                  borderRadius: BorderRadius.circular(22),
                  border: Border.all(color: border, width: 0.5),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'OBSERVED SIGNS',
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                        letterSpacing: 1.0,
                        color: textMuted,
                      ),
                    ),
                    const SizedBox(height: 10),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: tags
                          .map((t) => Container(
                                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                                decoration: BoxDecoration(
                                  color: bg,
                                  borderRadius: BorderRadius.circular(9999),
                                  border: Border.all(color: border, width: 0.6),
                                ),
                                child: Text(
                                  t,
                                  style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: fg),
                                ),
                              ))
                          .toList(),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),
            ],

            // Clinical Synthesis Card
            Container(
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                color: surface,
                borderRadius: BorderRadius.circular(22),
                border: Border.all(color: border, width: 0.5),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(6),
                        decoration: BoxDecoration(
                          color: fg,
                          shape: BoxShape.circle,
                        ),
                        child: Icon(
                          CupertinoIcons.sparkles,
                          size: 14,
                          color: bg,
                        ),
                      ),
                      const SizedBox(width: 8),
                      Text(
                        'Clinical Synthesis',
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w700,
                          color: fg,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: border,
                      borderRadius: BorderRadius.circular(16),
                    ),
                    child: Text(
                      l10n.medicalDisclaimer,
                      style: TextStyle(
                        fontSize: 14,
                        height: 1.45,
                        color: fg,
                      ),
                    ),
                  ),
                  if (_modelInfo != null) ...[
                    const SizedBox(height: 12),
                    GestureDetector(
                      onTap: () => setState(() => _showBenchmarkCard = !_showBenchmarkCard),
                      child: Row(
                        children: [
                          Icon(
                            _showBenchmarkCard
                                ? CupertinoIcons.chevron_down
                                : CupertinoIcons.chevron_right,
                            size: 14,
                            color: textMuted,
                          ),
                          const SizedBox(width: 6),
                          Text(
                            'Model Benchmarks & Dataset Caveats (v${_modelInfo!['version'] ?? ''})',
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                              color: textMuted,
                            ),
                          ),
                        ],
                      ),
                    ),
                    if (_showBenchmarkCard) ...[
                      const SizedBox(height: 8),
                      _buildBenchmarkSummary(_modelInfo!, textMuted, fg),
                    ],
                  ],
                ],
              ),
            ),
            const SizedBox(height: 24),

            // Recommended Interventions Section
            Text(
              l10n.recommendedInterventions.toUpperCase(),
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w700,
                letterSpacing: 1.2,
                color: textMuted,
              ),
            ),
            const SizedBox(height: 12),

            if (_isLoadingInterventions)
              const Center(child: Padding(padding: EdgeInsets.all(20), child: CupertinoActivityIndicator()))
            else if (_recommendations.isNotEmpty)
              ..._recommendations.map((rec) {
                final item = rec['intervention'] ?? rec;
                final title = item['title'] ?? 'Intervention';
                final desc = item['description'] ?? 'Targeted clinical activity.';

                return GestureDetector(
                  onTap: () => showInterventionDetailDialog(
                    context,
                    Map<String, dynamic>.from(item as Map),
                  ),
                  child: Container(
                    margin: const EdgeInsets.only(bottom: 12),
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
                            CupertinoIcons.lightbulb_fill,
                            size: 18,
                            color: fg,
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                title,
                                style: TextStyle(
                                  fontSize: 14,
                                  fontWeight: FontWeight.w700,
                                  color: fg,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                desc,
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: 12,
                                  color: textMuted,
                                ),
                              ),
                            ],
                          ),
                        ),
                        Icon(CupertinoIcons.chevron_right, size: 16, color: textSubtle),
                      ],
                    ),
                  ),
                );
              })
            else
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: surface,
                  borderRadius: BorderRadius.circular(22),
                  border: Border.all(color: border, width: 0.5),
                ),
                child: Row(
                  children: [
                    Icon(CupertinoIcons.info_circle, size: 18, color: textMuted),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        'Personalized recommendations could not be loaded for this student.',
                        style: TextStyle(fontSize: 13, color: textMuted),
                      ),
                    ),
                  ],
                ),
              ),

            const SizedBox(height: 32),

            // Action Buttons
            Row(
              children: [
                Expanded(
                  child: SizedBox(
                    height: 52,
                    child: CupertinoButton(
                      padding: EdgeInsets.zero,
                      color: fg,
                      borderRadius: BorderRadius.circular(9999),
                      onPressed: () => _exportPdfReport(l10n, fg),
                      child: Center(
                        child: Text(
                          l10n.exportPdfReport,
                          style: TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w700,
                            color: bg,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: SizedBox(
                    height: 52,
                    child: CupertinoButton(
                      padding: EdgeInsets.zero,
                      color: surface,
                      borderRadius: BorderRadius.circular(9999),
                      onPressed: () => Navigator.of(context).pop(),
                      child: Container(
                        width: double.infinity,
                        height: double.infinity,
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(9999),
                          border: Border.all(color: border, width: 0.5),
                        ),
                        child: Center(
                          child: Text(
                            l10n.doneText,
                            style: TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w600,
                              color: fg,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _probSegment(double weight, Color bg, Color fg, String label) {
    if (weight <= 0) return const SizedBox.shrink();
    return Expanded(
      flex: (weight * 100).round().clamp(1, 100),
      child: Container(
        height: double.infinity,
        color: bg,
        child: Center(
          child: Text(
            '${(weight * 100).round()}%',
            style: TextStyle(
              fontSize: 10,
              fontWeight: FontWeight.w700,
              color: fg,
            ),
          ),
        ),
      ),
    );
  }

  Widget _legendTick(String name, double val, Color textMuted, Color fg) {
    return Column(
      children: [
        Text(
          name,
          style: TextStyle(
            fontSize: 11,
            fontWeight: FontWeight.w600,
            color: textMuted,
          ),
        ),
        Text(
          '${(val * 100).round()}%',
          style: TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w700,
            color: fg,
          ),
        ),
      ],
    );
  }

  Widget _xaiSwitchChip(
    String label,
    _XaiMode mode,
    Color fg,
    Color bg,
    Color border,
    Color textMuted,
  ) {
    final active = _xaiMode == mode;
    return GestureDetector(
      onTap: () => setState(() => _xaiMode = mode),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
        decoration: BoxDecoration(
          color: active ? fg : border,
          borderRadius: BorderRadius.circular(9999),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 10,
            fontWeight: FontWeight.w700,
            color: active ? bg : textMuted,
          ),
        ),
      ),
    );
  }

  Widget _buildBenchmarkSummary(Map<String, dynamic> info, Color textMuted, Color fg) {
    final benchmarks = (info['benchmark_results'] as Map?) ?? {};
    final rows = benchmarks.entries.map((entry) {
      final m = (entry.value as Map?) ?? {};
      final cvAcc = (((m['cv_accuracy_mean'] as num?) ?? 0.0) * 100).toStringAsFixed(1);
      final testAcc = (((m['test_accuracy'] as num?) ?? 0.0) * 100).toStringAsFixed(1);
      final elevRec = (((m['elevated_recall'] as num?) ?? 0.0) * 100).toStringAsFixed(1);
      return '${entry.key}: CV $cvAcc% | Hold-out $testAcc% | Elevated Rec $elevRec%';
    }).join('\n');

    final caveat = (info['dataset_limitations'] ?? '').toString();
    return Text(
      '$rows\n\n$caveat',
      style: TextStyle(fontSize: 11, height: 1.4, color: textMuted),
    );
  }

  List<Widget> _buildContributionBars(
    Map<String, double> values,
    String suffix,
    Color fg,
    Color textMuted,
    Color border,
    Color textSubtle,
  ) {
    final sorted = values.entries.toList()
      ..sort((a, b) => b.value.abs().compareTo(a.value.abs()));
    final maxAbs =
        sorted.isEmpty ? 1.0 : sorted.first.value.abs().clamp(0.001, double.infinity);

    return sorted.take(6).map((e) {
      final name = e.key.replaceAll('_', ' ').replaceAll('difficulty', '').trim().toUpperCase();
      final val = e.value;
      final isPositive = val >= 0;
      final pctFactor = (val.abs() / maxAbs).clamp(0.1, 1.0);

      return Padding(
        padding: const EdgeInsets.only(bottom: 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  name,
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: fg,
                  ),
                ),
                Text(
                  '${isPositive ? '+' : ''}${val.toStringAsFixed(3)} $suffix',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: isPositive ? fg : textMuted,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 6),
            Stack(
              children: [
                Container(
                  height: 10,
                  width: double.infinity,
                  decoration: BoxDecoration(
                    color: border,
                    borderRadius: BorderRadius.circular(9999),
                  ),
                ),
                Positioned.fill(
                  child: Align(
                    alignment: Alignment.center,
                    child: Container(
                      width: 1,
                      color: textSubtle,
                    ),
                  ),
                ),
                Positioned.fill(
                  child: Align(
                    alignment: isPositive ? Alignment.centerLeft : Alignment.centerRight,
                    child: FractionallySizedBox(
                      widthFactor: 0.5 * pctFactor,
                      child: Container(
                        height: 10,
                        decoration: BoxDecoration(
                          color: isPositive ? fg : textMuted,
                          borderRadius: BorderRadius.circular(9999),
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      );
    }).toList();
  }

  List<Widget> _buildCompareContributionRows(
    Map<String, double> shap,
    Map<String, double> lime,
    Color fg,
    Color textMuted,
    Color border,
  ) {
    final keys = {...shap.keys, ...lime.keys}.toList()
      ..sort((a, b) => (shap[b]?.abs() ?? 0.0).compareTo(shap[a]?.abs() ?? 0.0));

    return keys.take(6).map((k) {
      final label = k.replaceAll('_', ' ').replaceAll('difficulty', '').trim().toUpperCase();
      final sVal = shap[k] ?? 0.0;
      final lVal = lime[k];
      return Container(
        margin: const EdgeInsets.only(bottom: 8),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        decoration: BoxDecoration(
          border: Border.all(color: border, width: 0.5),
          borderRadius: BorderRadius.circular(12),
        ),
        child: Row(
          children: [
            Expanded(
              child: Text(
                label,
                style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: fg),
              ),
            ),
            Text(
              'SHAP ${sVal >= 0 ? '+' : ''}${sVal.toStringAsFixed(3)}',
              style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: fg),
            ),
            const SizedBox(width: 12),
            Text(
              lVal != null
                  ? 'LIME ${lVal >= 0 ? '+' : ''}${lVal.toStringAsFixed(3)}'
                  : 'LIME N/A',
              style: TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: textMuted),
            ),
          ],
        ),
      );
    }).toList();
  }
}
