import '../../domain/entities/goal.dart';

/// Maps `goals` rows to entities and drafts to payloads.
class GoalModel {
  const GoalModel._();

  static Goal fromJson(Map<String, dynamic> json) => Goal(
    id: json['id'] as String,
    ownerId: json['owner_id'] as String,
    title: json['title'] as String,
    description: json['description'] as String?,
    dueDate: _day(json['due_date']),
    tone: _tone(json['tone'] as String?),
    completedAt: _time(json['completed_at']),
    archivedAt: _time(json['archived_at']),
    createdAt: _time(json['created_at']) ?? DateTime.now(),
    updatedAt: _time(json['updated_at']),
  );

  static Map<String, dynamic> insertJson(GoalDraft draft, String ownerId) => {
    'owner_id': ownerId,
    ...updateJson(draft),
  };

  static Map<String, dynamic> updateJson(GoalDraft draft) => {
    'title': draft.title.trim(),
    'description': _blankToNull(draft.description),
    'due_date': draft.dueDate == null ? null : day(draft.dueDate!),
    'tone': draft.tone.name,
  };

  /// A date column (`yyyy-mm-dd`), no time zone.
  static String day(DateTime d) =>
      '${d.year.toString().padLeft(4, '0')}-'
      '${d.month.toString().padLeft(2, '0')}-'
      '${d.day.toString().padLeft(2, '0')}';

  static String time(DateTime d) => d.toUtc().toIso8601String();

  static GoalTone _tone(String? value) => GoalTone.values.firstWhere(
    (t) => t.name == value,
    orElse: () => GoalTone.sage,
  );

  static DateTime? _day(Object? value) {
    if (value is! String) return null;
    final d = DateTime.tryParse(value);
    return d == null ? null : DateTime(d.year, d.month, d.day);
  }

  static DateTime? _time(Object? value) =>
      value is String ? DateTime.tryParse(value)?.toLocal() : null;

  static String? _blankToNull(String? s) =>
      s == null || s.trim().isEmpty ? null : s.trim();
}
