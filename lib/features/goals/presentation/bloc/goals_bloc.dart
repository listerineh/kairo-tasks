import 'dart:async';

import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:injectable/injectable.dart';

import '../../../../core/errors/failures.dart';
import '../../../../core/services/logger_service.dart';
import '../../../tasks/domain/entities/task_entity.dart';
import '../../domain/entities/goal.dart';
import '../../domain/goal_progress.dart';
import '../../domain/repositories/goal_repository.dart';

// Events

sealed class GoalsEvent extends Equatable {
  const GoalsEvent();

  @override
  List<Object?> get props => [];
}

class GoalsLoadRequested extends GoalsEvent {
  const GoalsLoadRequested();
}

/// The task list changed: progress and achievements are recomputed.
class GoalsTasksChanged extends GoalsEvent {
  const GoalsTasksChanged(this.tasks);
  final List<TaskEntity> tasks;

  @override
  List<Object?> get props => [tasks];
}

class GoalCreateRequested extends GoalsEvent {
  const GoalCreateRequested(this.draft);
  final GoalDraft draft;

  @override
  List<Object?> get props => [draft];
}

class GoalEdited extends GoalsEvent {
  const GoalEdited(this.goalId, this.draft);
  final String goalId;
  final GoalDraft draft;

  @override
  List<Object?> get props => [goalId, draft];
}

class GoalArchiveToggled extends GoalsEvent {
  const GoalArchiveToggled(this.goalId, {required this.archived});
  final String goalId;
  final bool archived;

  @override
  List<Object?> get props => [goalId, archived];
}

class GoalDeleted extends GoalsEvent {
  const GoalDeleted(this.goalId);
  final String goalId;

  @override
  List<Object?> get props => [goalId];
}

/// The "goal achieved" moment was shown.
class GoalAchievementSeen extends GoalsEvent {
  const GoalAchievementSeen();
}

class _GoalsUpdated extends GoalsEvent {
  const _GoalsUpdated(this.goals);
  final List<Goal> goals;

  @override
  List<Object?> get props => [goals];
}

// State

enum GoalsStatus { initial, loading, loaded, failure }

class GoalsState extends Equatable {
  const GoalsState({
    this.status = GoalsStatus.initial,
    this.goals = const [],
    this.achieved,
    this.lastCreatedId,
  });

  final GoalsStatus status;
  final List<Goal> goals;

  /// A goal whose last task was just completed, to celebrate once.
  final Goal? achieved;

  /// The goal created last in this session, so its page can open.
  final String? lastCreatedId;

  Goal? byId(String? id) {
    if (id == null) return null;
    for (final g in goals) {
      if (g.id == id) return g;
    }
    return null;
  }

  GoalsState copyWith({
    GoalsStatus? status,
    List<Goal>? goals,
    Goal? Function()? achieved,
    String? lastCreatedId,
  }) => GoalsState(
    status: status ?? this.status,
    goals: goals ?? this.goals,
    achieved: achieved == null ? this.achieved : achieved(),
    lastCreatedId: lastCreatedId ?? this.lastCreatedId,
  );

  @override
  List<Object?> get props => [status, goals, achieved, lastCreatedId];
}

// Bloc

/// My goals, with achievements detected from the task list it is fed
/// ([GoalsTasksChanged]). Progress itself is computed where it shows, from
/// both lists ([progressOf]).
@injectable
class GoalsBloc extends Bloc<GoalsEvent, GoalsState> {
  GoalsBloc(this._repository, {@ignoreParam DateTime Function()? clock})
    : _now = clock ?? DateTime.now,
      super(const GoalsState()) {
    on<GoalsLoadRequested>(_onLoad);
    on<_GoalsUpdated>(_onUpdated);
    on<GoalsTasksChanged>(_onTasks);
    on<GoalCreateRequested>(_onCreate);
    on<GoalEdited>(_onEdited);
    on<GoalArchiveToggled>(_onArchive);
    on<GoalDeleted>(_onDeleted);
    on<GoalAchievementSeen>(
      (_, emit) => emit(state.copyWith(achieved: () => null)),
    );
  }

  final GoalRepository _repository;
  final DateTime Function() _now;
  StreamSubscription<List<Goal>>? _subscription;
  List<TaskEntity> _tasks = const [];

  /// Set once a loaded task list arrived: before that, every goal would look
  /// empty and lose its `completedAt`.
  bool _tasksKnown = false;

  /// Whether each goal was complete at the last task snapshot, so only a
  /// change seen in this session celebrates.
  final Map<String, bool> _wasComplete = {};

  /// The completedAt last sent per goal, so a snapshot that arrives before
  /// the goal comes back updated doesn't send it again.
  final Map<String, bool> _sentComplete = {};

  Future<void> _onLoad(
    GoalsLoadRequested event,
    Emitter<GoalsState> emit,
  ) async {
    emit(state.copyWith(status: GoalsStatus.loading));
    await _subscription?.cancel();
    _subscription = _repository.watchGoals().listen(
      (goals) => add(_GoalsUpdated(goals)),
      onError: (Object e) {
        LoggerService.instance.warning('Goals', data: {'error': '$e'});
      },
    );
  }

  void _onUpdated(_GoalsUpdated event, Emitter<GoalsState> emit) {
    emit(state.copyWith(status: GoalsStatus.loaded, goals: event.goals));
    _settle(emit, celebrate: false);
  }

  void _onTasks(GoalsTasksChanged event, Emitter<GoalsState> emit) {
    _tasks = event.tasks;
    _tasksKnown = true;
    _settle(emit, celebrate: true);
  }

  /// Keeps each goal's `completedAt` in step with its tasks, and celebrates
  /// a goal seen going from unfinished to complete.
  void _settle(Emitter<GoalsState> emit, {required bool celebrate}) {
    if (state.status != GoalsStatus.loaded || !_tasksKnown) return;
    for (final goal in state.goals) {
      final progress = progressOf(goal, _tasks);
      final before = _wasComplete[goal.id];
      _wasComplete[goal.id] = progress.isComplete;
      final change = completionChange(goal, progress, _now());
      final complete = change?.completedAt != null;
      if (change != null && _sentComplete[goal.id] != complete) {
        _sentComplete[goal.id] = complete;
        unawaited(_repository.setCompletedAt(goal.id, change.completedAt));
      } else if (change == null) {
        _sentComplete.remove(goal.id);
      }
      if (celebrate &&
          before == false &&
          progress.isComplete &&
          !goal.isArchived) {
        emit(state.copyWith(achieved: () => goal));
      }
    }
  }

  Future<void> _onCreate(
    GoalCreateRequested event,
    Emitter<GoalsState> emit,
  ) async {
    final result = await _repository.createGoal(event.draft);
    result.fold(_log, (goal) => emit(state.copyWith(lastCreatedId: goal.id)));
  }

  Future<void> _onEdited(GoalEdited event, Emitter<GoalsState> emit) async =>
      (await _repository.updateGoal(
        event.goalId,
        event.draft,
      )).fold(_log, (_) {});

  Future<void> _onArchive(
    GoalArchiveToggled event,
    Emitter<GoalsState> emit,
  ) async => (await _repository.setArchived(
    event.goalId,
    archived: event.archived,
  )).fold(_log, (_) {});

  Future<void> _onDeleted(GoalDeleted event, Emitter<GoalsState> emit) async =>
      (await _repository.deleteGoal(event.goalId)).fold(_log, (_) {});

  static void _log(Failure failure) =>
      LoggerService.instance.warning('Goals', data: {'error': failure.message});

  @override
  Future<void> close() async {
    await _subscription?.cancel();
    return super.close();
  }
}
