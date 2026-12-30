import 'entities/task_entity.dart';
import 'task_sections.dart';

/// The segments of the Todas page.
enum TasksSegment {
  all,

  /// Unfinished tasks with a date (overdue, today, upcoming).
  dated,

  /// Unfinished tasks without a date ("Algún día").
  someday,

  /// Completed tasks.
  done;

  /// The value used in `/calendar?view=list&show=` (its [name]).
  static TasksSegment fromQuery(String? value) => switch (value) {
    'dated' => dated,
    'someday' => someday,
    'done' => done,
    _ => all,
  };
}

/// The tasks the Todas page shows: [segment], then [priority], then [query]
/// (title or description, ignoring case and accents).
List<TaskEntity> filterTasks(
  Iterable<TaskEntity> tasks, {
  required TasksSegment segment,
  TaskPriority? priority,
  String query = '',
}) {
  final needle = foldForSearch(query.trim());
  return [
    for (final t in tasks)
      if (_inSegment(t, segment) &&
          (priority == null || t.priority == priority) &&
          (needle.isEmpty ||
              foldForSearch(t.title).contains(needle) ||
              foldForSearch(t.description ?? '').contains(needle)))
        t,
  ];
}

bool _inSegment(TaskEntity t, TasksSegment segment) {
  final done = t.status == TaskStatus.completed;
  final dated = taskDate(t) != null;
  return switch (segment) {
    TasksSegment.all => true,
    TasksSegment.dated => !done && dated,
    TasksSegment.someday => !done && !dated,
    TasksSegment.done => done,
  };
}

const _accents = {
  'á': 'a', 'à': 'a', 'ä': 'a', 'â': 'a', 'ã': 'a', //
  'é': 'e', 'è': 'e', 'ë': 'e', 'ê': 'e', //
  'í': 'i', 'ì': 'i', 'ï': 'i', 'î': 'i', //
  'ó': 'o', 'ò': 'o', 'ö': 'o', 'ô': 'o', 'õ': 'o', //
  'ú': 'u', 'ù': 'u', 'ü': 'u', 'û': 'u', //
  'ñ': 'n', 'ç': 'c',
};

/// Lower case without accents, so "Reunión" matches "reunion".
String foldForSearch(String s) {
  final lower = s.toLowerCase();
  final out = StringBuffer();
  for (final ch in lower.split('')) {
    out.write(_accents[ch] ?? ch);
  }
  return out.toString();
}
