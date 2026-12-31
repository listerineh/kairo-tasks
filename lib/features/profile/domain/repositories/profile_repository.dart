import 'package:dartz/dartz.dart';

import '../../../../core/errors/failures.dart';
import '../entities/profile.dart';

/// The signed-in user's profile.
abstract class ProfileRepository {
  /// The last profile loaded on this device, for showing it offline.
  Future<Profile?> cachedProfile();

  Future<Either<Failure, Profile>> getProfile();

  /// The profile each time it changes on this device, so the screens that
  /// show it agree.
  Stream<Profile> get changes;

  /// Saves name, username and (when [ProfileDraft.avatarPath] is set) a new
  /// photo. A [UsernameTakenFailure] means someone else has the username.
  Future<Either<Failure, Profile>> updateProfile(ProfileDraft draft);

  Future<Either<Failure, Unit>> setColor(String color);

  Future<Either<Failure, Unit>> setCalendarPublic({required bool value});

  Future<Either<Failure, Unit>> setActivityVisibility(ActivityVisibility value);

  /// Deletes the account and everything it owns, on the server and on this
  /// device. The session is no longer valid afterwards; sign out next.
  Future<Either<Failure, Unit>> deleteAccount();
}
