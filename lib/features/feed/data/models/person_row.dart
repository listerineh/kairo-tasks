import '../../domain/entities/feed_item.dart';
import '../../domain/entities/person.dart';
import '../../domain/repositories/person_repository.dart';
import 'feed_row.dart';

/// The answer of `get_profile_activity` as a page.
PersonPage personPageFrom(
  Map<String, dynamic> answer, {
  required String me,
  required int limit,
}) {
  final rows = jsonRows(answer['items']);
  final totals = answer['totals'];
  return PersonPage(
    feedPageFrom(rows, me: me, limit: limit),
    person: totals is Map<String, dynamic> ? _person(totals, me: me) : null,
    unseen: {
      for (final row in rows)
        if (row['shared'] == false) row['id'] as String,
    },
  );
}

Person _person(Map<String, dynamic> totals, {required String me}) {
  final today = totals['today'] as String?;
  return Person(
    streak: _int(totals['streak'], 'current'),
    weekTasks: _int(totals['week'], 'tasks'),
    activity: today == null
        ? const TotalsOnly()
        : SharedActivity(
            today: DateTime.parse(today),
            week: [
              for (final d in jsonRows(totals['week_days']))
                WeekDay(DateTime.parse(d['day'] as String), _int(d, 'tasks')),
            ],
            photos: _int(totals, 'photos'),
            lastPhotos: [
              for (final row in jsonRows(totals['last_photos']))
                if (feedItemFrom(row, me: me) case final TaskItem item
                    when item.photo != null)
                  item,
            ],
          ),
  );
}

int _int(Object? of, String key) =>
    of is Map ? (of[key] as num?)?.toInt() ?? 0 : 0;

List<Map<String, dynamic>> jsonRows(Object? raw) => [
  if (raw is List)
    for (final r in raw) Map<String, dynamic>.from(r as Map),
];
