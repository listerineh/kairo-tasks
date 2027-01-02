import '../../../photos/domain/entities/task_photo.dart';
import '../../domain/entities/feed_item.dart';
import '../../domain/entities/reaction.dart';
import '../../domain/repositories/feed_repository.dart';

/// Rows of `get_feed` as a page. A row of a kind this version does not know
/// is skipped, but still counts to know where the next page starts.
FeedPage feedPageFrom(
  List<Map<String, dynamic>> rows, {
  required String me,
  required int limit,
}) {
  final last = rows.lastOrNull;
  return FeedPage(
    [for (final row in rows) ?feedItemFrom(row, me: me)],
    next: last == null || rows.length < limit
        ? null
        : FeedCursor(last['occurred_at'] as String, last['id'] as String),
  );
}

FeedItem? feedItemFrom(Map<String, dynamic> row, {required String me}) {
  final id = row['id'] as String;
  final at = DateTime.parse(row['occurred_at'] as String).toLocal();
  final day = DateTime.parse(row['day'] as String);
  final actorId = row['actor_id'] as String;
  final actor = FeedActor(
    id: actorId,
    displayName: row['actor_display_name'] as String?,
    username: row['actor_username'] as String?,
    avatarUrl: row['actor_avatar_url'] as String?,
    color: row['actor_color'] as String?,
    isMe: actorId == me,
  );
  final title = row['title'] as String?;
  final goal = row['goal_title'] as String?;
  final reactions = _reactions(row);

  switch (row['kind']) {
    case 'task' when title != null:
      return TaskItem(
        id: id,
        actor: actor,
        at: at,
        day: day,
        title: title,
        goalTitle: goal,
        taskId: row['task_id'] as String?,
        photo: _photo(row, id: id, owner: actorId, at: at),
        reactions: reactions,
      );
    case 'goal' when goal != null:
      return GoalItem(
        id: id,
        actor: actor,
        at: at,
        day: day,
        title: goal,
        reactions: reactions,
      );
    case 'streak' when row['streak_days'] != null:
      return StreakItem(
        id: id,
        actor: actor,
        at: at,
        day: day,
        days: row['streak_days'] as int,
        reactions: reactions,
      );
    case 'day':
      return DayItem(
        id: id,
        actor: actor,
        at: at,
        day: day,
        tasks: row['tasks'] as int? ?? 0,
        goals: row['goals'] as int? ?? 0,
        reactions: reactions,
      );
    default:
      return null;
  }
}

TaskPhoto? _photo(
  Map<String, dynamic> row, {
  required String id,
  required String owner,
  required DateTime at,
}) {
  final path = row['photo_path'] as String?;
  final width = row['photo_width'] as int? ?? 0;
  final height = row['photo_height'] as int? ?? 0;
  if (path == null || width <= 0 || height <= 0) return null;
  return TaskPhoto(
    id: id,
    taskId: row['task_id'] as String? ?? id,
    ownerId: owner,
    path: path,
    thumbPath: row['thumb_path'] as String? ?? path,
    width: width,
    height: height,
    takenAt: at,
  );
}

CardReactions _reactions(Map<String, dynamic> row) {
  final mine = ReactionKind.parse(row['my_reaction'] as String?);
  final others = row['reactions'];
  if (others is! Map) return CardReactions(mine: mine);
  return CardReactions(
    mine: mine,
    others: others['others'] as int? ?? 0,
    kinds: _kinds(others['kinds']),
    name: others['name'] as String?,
  );
}

/// Two that this version does not know are the same paw.
List<ReactionKind> _kinds(Object? names) => {
  if (names is List)
    for (final name in names) ?ReactionKind.parse(name as String?),
}.toList();

/// The answer of `get_reactions`.
Reactors reactorsFrom(Map<String, dynamic> row, {required String me}) =>
    Reactors([
      for (final p in row['people'] as List? ?? const [])
        if (p case final Map<String, dynamic> p)
          Reactor(
            FeedActor(
              id: p['id'] as String,
              displayName: p['display_name'] as String?,
              username: p['username'] as String?,
              avatarUrl: p['avatar_url'] as String?,
              color: p['color'] as String?,
              isMe: p['id'] == me,
            ),
            ReactionKind.parse(p['kind'] as String?) ?? ReactionKind.paw,
          ),
    ], more: row['more'] as int? ?? 0);

/// How a card is called on this device: the same from its row and from its
/// target.
String targetKey(ReactionTarget target) => switch (target) {
  ActivityTarget(:final activityId) => 'activity:$activityId',
  DayTarget(:final actorId, :final day) => 'day:$actorId:${_date(day)}',
};

/// The target called [key].
ReactionTarget targetFromKey(String key) => switch (key.split(':')) {
  ['day', final actor, final day] => DayTarget(actor, DateTime.parse(day)),
  [_, final id] => ActivityTarget(id),
  _ => throw FormatException('Not a target', key),
};

/// The card as the three functions of the server take it.
Map<String, dynamic> targetParams(ReactionTarget target) => switch (target) {
  ActivityTarget(:final activityId) => {'p_activity': activityId},
  DayTarget(:final actorId, :final day) => {
    'p_actor': actorId,
    'p_day': _date(day),
  },
};

/// [rows] with my reactions from [chosen], which the server may not have yet.
List<Map<String, dynamic>> withMyReactions(
  List<Map<String, dynamic>> rows,
  Map<String, String?> chosen,
) => [
  for (final row in rows)
    if (chosen.containsKey(_rowKey(row)))
      {...row, 'my_reaction': chosen[_rowKey(row)]}
    else
      row,
];

String _rowKey(Map<String, dynamic> row) => row['kind'] == 'day'
    ? 'day:${row['actor_id']}:${row['day']}'
    : 'activity:${row['id']}';

String _date(DateTime day) => day.toIso8601String().substring(0, 10);
