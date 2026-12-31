import 'dart:async';

import 'package:dartz/dartz.dart';
import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:injectable/injectable.dart';

import '../../../../core/errors/failures.dart';
import '../../../../core/network/reachability.dart';
import '../../domain/entities/profile.dart';
import '../../domain/repositories/profile_repository.dart';

/// [offline]: nothing cached yet and the server can't be reached; the page
/// waits for the connection instead of showing an error.
enum ProfileStatus { loading, ready, failure, offline }

/// Why a save did not go through; the sheet shows a message for each.
enum ProfileSaveError { nameMissing, usernameInvalid, usernameTaken, failed }

/// Where deleting the account stands. [deleted] means the server is done and
/// the page should sign out.
enum AccountDeletion { idle, deleting, failed, deleted }

class ProfileState extends Equatable {
  const ProfileState({
    this.status = ProfileStatus.loading,
    this.profile,
    this.saving = false,
    this.saveError,
    this.saveCount = 0,
    this.updateFailed = 0,
    this.deletion = AccountDeletion.idle,
  });

  final ProfileStatus status;
  final Profile? profile;
  final bool saving;
  final ProfileSaveError? saveError;

  /// Bumped after each successful save, so the sheet knows to close.
  final int saveCount;

  /// Bumped when a quick setting (color, visibility) failed and rolled back.
  final int updateFailed;

  final AccountDeletion deletion;

  ProfileState copyWith({
    ProfileStatus? status,
    Profile? profile,
    bool? saving,
    ProfileSaveError? saveError,
    bool clearSaveError = false,
    int? saveCount,
    int? updateFailed,
    AccountDeletion? deletion,
  }) => ProfileState(
    status: status ?? this.status,
    profile: profile ?? this.profile,
    saving: saving ?? this.saving,
    saveError: clearSaveError ? null : saveError ?? this.saveError,
    saveCount: saveCount ?? this.saveCount,
    updateFailed: updateFailed ?? this.updateFailed,
    deletion: deletion ?? this.deletion,
  );

  @override
  List<Object?> get props => [
    status,
    profile,
    saving,
    saveError,
    saveCount,
    updateFailed,
    deletion,
  ];
}

/// Yo: loads the profile, saves edits, and flips quick settings
/// optimistically.
@injectable
class ProfileCubit extends Cubit<ProfileState> {
  ProfileCubit(this._repository) : super(const ProfileState()) {
    // Coming back online refreshes what was shown from the cache.
    _reconnect = Reachability.instance.changes
        .where((online) => online)
        .listen((_) => unawaited(load()));
    // The same setting changed from another screen (the Muro).
    _changes = _repository.changes.listen((profile) {
      if (state.profile != null) emit(state.copyWith(profile: profile));
    });
  }

  final ProfileRepository _repository;
  late final StreamSubscription<bool> _reconnect;
  late final StreamSubscription<Profile> _changes;

  /// Shows the cached profile at once, then the server's.
  Future<void> load() async {
    if (state.profile == null) {
      final cached = await _repository.cachedProfile();
      if (cached != null && !isClosed && state.profile == null) {
        emit(state.copyWith(status: ProfileStatus.ready, profile: cached));
      }
    }
    final result = await _repository.getProfile();
    if (isClosed) return;
    result.fold(
      (failure) => emit(
        state.copyWith(
          status: state.profile != null
              ? ProfileStatus.ready
              : failure is NetworkFailure
              ? ProfileStatus.offline
              : ProfileStatus.failure,
        ),
      ),
      (profile) =>
          emit(state.copyWith(status: ProfileStatus.ready, profile: profile)),
    );
  }

  @override
  Future<void> close() async {
    await _reconnect.cancel();
    await _changes.cancel();
    return super.close();
  }

  Future<void> save(ProfileDraft draft) async {
    final current = state.profile;
    if (current == null || state.saving) return;
    final clean = draft.normalized();
    final error = clean.displayName.isEmpty
        ? ProfileSaveError.nameMissing
        // Only a changed username has to follow the rules, so older
        // usernames never block saving a new name or photo.
        : clean.username != current.username &&
              !ProfileDraft.usernamePattern.hasMatch(clean.username)
        ? ProfileSaveError.usernameInvalid
        : null;
    if (error != null) {
      emit(state.copyWith(saveError: error));
      return;
    }

    emit(state.copyWith(saving: true, clearSaveError: true));
    final result = await _repository.updateProfile(clean);
    result.fold(
      (failure) => emit(
        state.copyWith(
          saving: false,
          saveError: failure is UsernameTakenFailure
              ? ProfileSaveError.usernameTaken
              : ProfileSaveError.failed,
        ),
      ),
      (profile) => emit(
        state.copyWith(
          saving: false,
          profile: profile,
          saveCount: state.saveCount + 1,
        ),
      ),
    );
  }

  /// Forgets the last save error, e.g. when the sheet opens again.
  void clearError() => emit(state.copyWith(clearSaveError: true));

  Future<void> setColor(String color) => _quick(
    (p) => p.copyWith(color: color),
    () => _repository.setColor(color),
  );

  Future<void> setCalendarPublic({required bool value}) => _quick(
    (p) => p.copyWith(calendarPublic: value),
    () => _repository.setCalendarPublic(value: value),
  );

  Future<void> setActivityVisibility(ActivityVisibility value) => _quick(
    (p) => p.copyWith(activityVisibility: value),
    () => _repository.setActivityVisibility(value),
  );

  /// Deletes the account for good. Only call it after the user confirmed.
  Future<void> deleteAccount() async {
    if (state.deletion == AccountDeletion.deleting ||
        state.deletion == AccountDeletion.deleted) {
      return;
    }
    emit(state.copyWith(deletion: AccountDeletion.deleting));
    final result = await _repository.deleteAccount();
    emit(
      state.copyWith(
        deletion: result.isRight()
            ? AccountDeletion.deleted
            : AccountDeletion.failed,
      ),
    );
  }

  Future<void> _quick(
    Profile Function(Profile) change,
    Future<Either<Failure, Unit>> Function() write,
  ) async {
    final before = state.profile;
    if (before == null) return;
    emit(state.copyWith(profile: change(before)));
    final result = await write();
    if (result.isLeft()) {
      emit(
        state.copyWith(profile: before, updateFailed: state.updateFailed + 1),
      );
    }
  }
}
