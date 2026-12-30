import 'dart:async';

import 'package:bloc_test/bloc_test.dart';
import 'package:dartz/dartz.dart';
import 'package:kairotasks/core/errors/failures.dart';
import 'package:kairotasks/core/session/current_user.dart';
import 'package:kairotasks/features/social/domain/services/focus_presence.dart';
import 'package:kairotasks/features/streak/domain/repositories/streak_repository.dart';
import 'package:kairotasks/features/tasks/data/datasources/task_remote_datasource.dart';
import 'package:kairotasks/features/tasks/domain/services/task_reminders.dart';
import 'package:kairotasks/features/tasks/domain/usecases/create_task.dart';
import 'package:kairotasks/features/tasks/domain/usecases/delete_task.dart';
import 'package:kairotasks/features/tasks/domain/usecases/set_task_completed.dart';
import 'package:kairotasks/features/tasks/domain/usecases/update_task.dart';
import 'package:kairotasks/features/tasks/domain/usecases/watch_tasks.dart';
import 'package:kairotasks/features/tasks/presentation/bloc/tasks_bloc.dart';
import 'package:mocktail/mocktail.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class MockSupabaseClient extends Mock implements SupabaseClient {}

class MockGoTrueClient extends Mock implements GoTrueClient {}

class MockSession extends Mock implements Session {}

class MockTaskRemoteDataSource extends Mock implements TaskRemoteDataSource {}

class MockTaskReminders extends Mock implements TaskReminders {}

class MockWatchTasks extends Mock implements WatchTasks {}

class MockCreateTask extends Mock implements CreateTask {}

class MockUpdateTask extends Mock implements UpdateTask {}

class MockSetTaskCompleted extends Mock implements SetTaskCompleted {}

class MockDeleteTask extends Mock implements DeleteTask {}

class FakeCurrentUser implements CurrentUser {
  FakeCurrentUser([this.id = 'me']);

  @override
  final String? id;
}

class MockTasksBloc extends MockBloc<TasksEvent, TasksState>
    implements TasksBloc {}

/// A [FocusPresence] that shares nothing and sees nobody focusing.
class NoFocusPresence implements FocusPresence {
  @override
  Future<void> share({required DateTime until}) async {}

  @override
  Future<void> stop() async {}

  @override
  Stream<Map<String, DateTime>> watch(List<String> friendIds) =>
      const Stream.empty();
}

/// Earned days kept in memory, with the real repository's rules: a day is
/// added once and never removed.
class FakeStreakRepository implements StreakRepository {
  FakeStreakRepository([Set<DateTime>? days]) : days = {...?days};

  final Set<DateTime> days;
  final _changes = StreamController<Set<DateTime>>.broadcast();
  int backfills = 0;

  @override
  Stream<Set<DateTime>> watchDays() async* {
    yield {...days};
    yield* _changes.stream;
  }

  @override
  Future<Either<Failure, bool>> recordDay(DateTime at) async {
    final added = days.add(DateTime(at.year, at.month, at.day));
    if (added) _changes.add({...days});
    return Right(added);
  }

  @override
  Future<void> backfill(Iterable<DateTime> more) async {
    backfills++;
    days.addAll(more);
    _changes.add({...days});
  }
}
