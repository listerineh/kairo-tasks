import 'package:dartz/dartz.dart';

import '../../../../core/errors/failures.dart';
import '../../../social/domain/entities/person.dart';
import '../entities/report.dart';

/// Blocking and reporting. The other person is never told.
abstract class SafetyRepository {
  /// The people I blocked, newest first.
  Future<Either<Failure, List<Person>>> blockedPeople();

  Future<Either<Failure, Unit>> block(String userId);

  /// Only the block goes away: the friendship does not come back.
  Future<Either<Failure, Unit>> unblock(String userId);

  /// Hides [target] from me and sends it to be reviewed; with [block], also
  /// blocks who made it. [TooManyReportsFailure] after 20 in a day.
  Future<Either<Failure, Unit>> report(
    ReportTarget target,
    ReportReason reason, {
    String? note,
    bool block = false,
  });
}
