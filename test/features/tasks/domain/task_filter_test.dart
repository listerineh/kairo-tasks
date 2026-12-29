import 'package:flutter_test/flutter_test.dart';
import 'package:kairotasks/features/tasks/domain/entities/task_entity.dart';
import 'package:kairotasks/features/tasks/domain/task_filter.dart';

void main() {
  TaskEntity task(
    String id, {
    String? title,
    String? description,
    DateTime? due,
    bool done = false,
    TaskPriority priority = TaskPriority.medium,
  }) => TaskEntity(
    id: id,
    ownerId: 'me',
    title: title ?? id,
    description: description,
    dueDate: due,
    priority: priority,
    status: done ? TaskStatus.completed : TaskStatus.pending,
    createdAt: DateTime(2026),
  );

  final tasks = [
    task('dated', due: DateTime(2026, 10, 22)),
    task('someday'),
    task('done', done: true),
    task('urgent', priority: TaskPriority.urgent),
    task('meeting', title: 'Reunión con Ana', description: 'Llevar el café'),
  ];

  List<String> ids(List<TaskEntity> l) => [for (final t in l) t.id];

  test('segments', () {
    expect(ids(filterTasks(tasks, segment: TasksSegment.all)), [
      'dated',
      'someday',
      'done',
      'urgent',
      'meeting',
    ]);
    expect(ids(filterTasks(tasks, segment: TasksSegment.dated)), ['dated']);
    expect(ids(filterTasks(tasks, segment: TasksSegment.someday)), [
      'someday',
      'urgent',
      'meeting',
    ]);
    expect(ids(filterTasks(tasks, segment: TasksSegment.done)), ['done']);
  });

  test('priority narrows the segment', () {
    expect(
      ids(
        filterTasks(
          tasks,
          segment: TasksSegment.someday,
          priority: TaskPriority.urgent,
        ),
      ),
      ['urgent'],
    );
  });

  test('search ignores case and accents, in title and description', () {
    expect(
      ids(filterTasks(tasks, segment: TasksSegment.all, query: 'REUNION')),
      ['meeting'],
    );
    expect(
      ids(filterTasks(tasks, segment: TasksSegment.all, query: ' cafe ')),
      ['meeting'],
    );
    expect(
      filterTasks(tasks, segment: TasksSegment.done, query: 'reunión'),
      isEmpty,
    );
  });

  test('the query parameter picks the segment', () {
    expect(TasksSegment.fromQuery('someday'), TasksSegment.someday);
    expect(TasksSegment.fromQuery(null), TasksSegment.all);
    expect(TasksSegment.fromQuery('nope'), TasksSegment.all);
  });
}
