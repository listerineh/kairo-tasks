import 'package:equatable/equatable.dart';

abstract class Failure extends Equatable implements Exception {
  const Failure({this.message = 'An unexpected error occurred'});

  final String message;

  @override
  List<Object> get props => [message];
}

class ServerFailure extends Failure {
  const ServerFailure({super.message = 'Server error occurred'});
}

class CacheFailure extends Failure {
  const CacheFailure({super.message = 'Cache error occurred'});
}

class NetworkFailure extends Failure {
  const NetworkFailure({super.message = 'No internet connection'});
}

class AuthFailure extends Failure {
  const AuthFailure({super.message = 'Authentication failed'});
}

class ValidationFailure extends Failure {
  const ValidationFailure({required super.message});
}

/// Another profile already uses the username.
class UsernameTakenFailure extends Failure {
  const UsernameTakenFailure({super.message = 'Username taken'});
}

/// More reports in a day than the server takes.
class TooManyReportsFailure extends Failure {
  const TooManyReportsFailure({super.message = 'Too many reports'});
}

/// A nudge for the same person and task went out less than 30 minutes ago.
class NudgeTooSoonFailure extends Failure {
  const NudgeTooSoonFailure({super.message = 'Nudged recently'});
}
