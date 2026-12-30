import 'package:dartz/dartz.dart';

import '../../../../core/errors/failures.dart';
import '../entities/goal.dart';

/// My goals, offline-first like tasks: reads show the device copy first,
/// writes are queued and sent when online.
abstract class GoalRepository {
  Stream<List<Goal>> watchGoals();

  Future<Either<Failure, Goal>> createGoal(GoalDraft draft);

  Future<Either<Failure, Unit>> updateGoal(String id, GoalDraft draft);

  /// Sets or clears when the goal was achieved.
  Future<Either<Failure, Unit>> setCompletedAt(String id, DateTime? at);

  Future<Either<Failure, Unit>> setArchived(
    String id, {
    required bool archived,
  });

  /// Deletes the goal; its tasks stay, without a goal.
  Future<Either<Failure, Unit>> deleteGoal(String id);
}
