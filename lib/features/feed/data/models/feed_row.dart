import '../../../photos/domain/entities/task_photo.dart';
import '../../domain/entities/feed_item.dart';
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
      );
    case 'goal' when goal != null:
      return GoalItem(id: id, actor: actor, at: at, day: day, title: goal);
    case 'streak' when row['streak_days'] != null:
      return StreakItem(
        id: id,
        actor: actor,
        at: at,
        day: day,
        days: row['streak_days'] as int,
      );
    case 'day':
      return DayItem(
        id: id,
        actor: actor,
        at: at,
        day: day,
        tasks: row['tasks'] as int? ?? 0,
        goals: row['goals'] as int? ?? 0,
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
