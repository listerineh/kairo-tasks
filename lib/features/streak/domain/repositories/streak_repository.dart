import 'package:dartz/dartz.dart';

import '../../../../core/errors/failures.dart';

/// The days on which the user earned their streak. A day, once earned,
/// stays: deleting or unchecking a task never takes it back.
abstract class StreakRepository {
  /// The earned days (local dates at midnight): the device copy first, then
  /// again after the server's days are merged in.
  Stream<Set<DateTime>> watchDays();

  /// Records the local day of [at]. Right(true) when the day is new, so
  /// the first completion of a day can be celebrated once.
  Future<Either<Failure, bool>> recordDay(DateTime at);

  /// Stores the days not stored yet, once per user on this device (the
  /// completions the app already knew of before days were stored).
  Future<void> backfill(Iterable<DateTime> days);
}
