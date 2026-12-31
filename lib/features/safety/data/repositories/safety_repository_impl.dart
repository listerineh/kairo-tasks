import 'package:dartz/dartz.dart';
import 'package:injectable/injectable.dart';

import '../../../../core/cache/json_cache.dart';
import '../../../../core/errors/exceptions.dart';
import '../../../../core/errors/failures.dart';
import '../../../../core/network/guard_remote.dart';
import '../../../../core/session/current_user.dart';
import '../../../../core/session/people_changes.dart';
import '../../../social/domain/entities/person.dart';
import '../../domain/entities/report.dart';
import '../../domain/repositories/safety_repository.dart';
import '../datasources/safety_remote_datasource.dart';

@LazySingleton(as: SafetyRepository)
class SafetyRepositoryImpl implements SafetyRepository {
  SafetyRepositoryImpl(this._remote, this._user, this._cache, this._people);

  final SafetyRemoteDataSource _remote;
  final CurrentUser _user;
  final JsonCache _cache;
  final PeopleChanges _people;

  /// SQLSTATE for more than 20 reports in a day (see
  /// `20261231000005_reports.sql`).
  static const _tooMany = 'KR001';

  @override
  Future<Either<Failure, List<Person>>> blockedPeople() => _cache.readThrough(
    userId: _user.id,
    key: 'blocked_people',
    fetch: _remote.blockedPeople,
    build: (raw) => [
      for (final row in raw! as List)
        if (row case final Map<dynamic, dynamic> person)
          Person(
            id: person['id'] as String,
            username: person['username'] as String?,
            displayName: person['display_name'] as String?,
            avatarUrl: person['avatar_url'] as String?,
          ),
    ],
  );

  @override
  Future<Either<Failure, Unit>> block(String userId) =>
      _change(() => _remote.block(userId));

  @override
  Future<Either<Failure, Unit>> unblock(String userId) =>
      _change(() => _remote.unblock(userId));

  @override
  Future<Either<Failure, Unit>> report(
    ReportTarget target,
    ReportReason reason, {
    String? note,
    bool block = false,
  }) => _change(
    () => _remote.report({
      'p_kind': target.kind.name,
      'p_target': target.id,
      'p_reason': reason.name,
      'p_note': note,
      'p_block': block,
    }),
  );

  /// Runs [body] and, once the server agrees, has everyone read again.
  Future<Either<Failure, Unit>> _change(Future<void> Function() body) async {
    if (_user.id == null) {
      return const Left(AuthFailure(message: 'Not signed in'));
    }
    try {
      await guardRemote(body);
      _people.notify();
      return const Right(unit);
    } on NetworkException catch (e) {
      return Left(NetworkFailure(message: e.message));
    } on ServerException catch (e) {
      if (e.code == _tooMany) return const Left(TooManyReportsFailure());
      return Left(ServerFailure(message: e.message));
    }
  }
}
