import 'package:flutter/material.dart';

/// Monochrome HIG badge displaying a student's categorical screening indicator.
class MonochromeRiskBadge extends StatelessWidget {
  final String riskLevel;
  final bool isDark;

  const MonochromeRiskBadge({
    super.key,
    required this.riskLevel,
    required this.isDark,
  });

  @override
  Widget build(BuildContext context) {
    final normRisk = riskLevel.trim().toLowerCase();
    final Color bg;
    final Color fg;
    Border? border;

    if (normRisk == 'none' || normRisk == 'baseline' || normRisk == 'low') {
      bg = isDark ? const Color(0xFF000000) : const Color(0xFFFFFFFF);
      fg = isDark ? const Color(0xFFFFFFFF) : const Color(0xFF111111);
      border = Border.all(color: fg, width: 1);
    } else if (normRisk == 'mild' || normRisk == 'pending') {
      bg = isDark ? const Color(0xFF333333) : const Color(0xFFE5E5EA);
      fg = isDark ? const Color(0xFFFFFFFF) : const Color(0xFF111111);
    } else if (normRisk == 'moderate') {
      bg = isDark ? const Color(0xFF666666) : const Color(0xFF555555);
      fg = const Color(0xFFFFFFFF);
    } else {
      bg = isDark ? const Color(0xFFFFFFFF) : const Color(0xFF111111);
      fg = isDark ? const Color(0xFF000000) : const Color(0xFFFFFFFF);
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(6),
        border: border,
      ),
      child: Text(
        riskLevel.toUpperCase(),
        style: TextStyle(
          fontSize: 9,
          fontWeight: FontWeight.w700,
          color: fg,
          letterSpacing: 0.5,
        ),
      ),
    );
  }
}

/// Shared modal dialog displaying intervention instructions, materials, and objectives.
Future<void> showInterventionDetailDialog(
  BuildContext context,
  Map<String, dynamic> activity, {
  bool? isCompleted,
  VoidCallback? onToggleComplete,
}) {
  final title = (activity['title'] ?? 'Learning Activity').toString();
  final category = (activity['category'] ?? 'general').toString();
  final duration = activity['duration_minutes'] ?? 15;
  final body =
      (activity['instructions'] ?? activity['description'] ?? 'Follow guided practice.').toString();
  final materials = (activity['materials_needed'] ?? 'None').toString();
  final objectives = activity['learning_objectives']?.toString();

  final lines = <String>[
    'Category: $category ($duration min)',
    '',
    body,
    '',
    'Materials: $materials',
    if (objectives != null && objectives.isNotEmpty) 'Objectives: $objectives',
  ];

  return showDialog<void>(
    context: context,
    builder: (dialogCtx) => AlertDialog(
      title: Text(title),
      content: Text(lines.join('\n')),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(dialogCtx),
          child: const Text('Close'),
        ),
        if (onToggleComplete != null && isCompleted != null)
          FilledButton(
            onPressed: () {
              Navigator.pop(dialogCtx);
              onToggleComplete();
            },
            child: Text(isCompleted ? 'Mark Undone' : 'Mark Complete'),
          ),
      ],
    ),
  );
}
