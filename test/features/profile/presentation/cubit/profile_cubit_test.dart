import 'dart:async';

import 'package:bloc_test/bloc_test.dart';
import 'package:dartz/dartz.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kairotasks/core/errors/failures.dart';
import 'package:kairotasks/features/profile/domain/entities/profile.dart';
import 'package:kairotasks/features/profile/domain/repositories/profile_repository.dart';
import 'package:kairotasks/features/profile/presentation/cubit/profile_cubit.dart';
import 'package:mocktail/mocktail.dart';

class MockProfileRepository extends Mock implements ProfileRepository {}

void main() {
  const me = Profile(
    id: 'me',
    displayName: 'Sebas',
    username: 'old-name',
    color: '#3E8A62',
  );
  const ready = ProfileState(status: ProfileStatus.ready, profile: me);
  const cachedMe = Profile(
    id: 'me',
    displayName: 'Cached',
    username: 'old-name',
    color: '#3E8A62',
  );

  late MockProfileRepository repo;
  late StreamController<Profile> changes;

  setUpAll(
    () => registerFallbackValue(
      const ProfileDraft(displayName: '', username: ''),
    ),
  );

  setUp(() {
    changes = StreamController<Profile>.broadcast();
    addTearDown(changes.close);
    repo = MockProfileRepository();
    when(() => repo.cachedProfile()).thenAnswer((_) async => null);
    when(() => repo.changes).thenAnswer((_) => changes.stream);
  });

  ProfileCubit build() => ProfileCubit(repo);

  blocTest<ProfileCubit, ProfileState>(
    'shows a setting changed from another screen',
    build: build,
    seed: () => ready,
    act: (_) => changes.add(
      me.copyWith(activityVisibility: ActivityVisibility.details),
    ),
    expect: () => [
      ready.copyWith(
        profile: me.copyWith(activityVisibility: ActivityVisibility.details),
      ),
    ],
  );

  blocTest<ProfileCubit, ProfileState>(
    'loads the profile',
    setUp: () =>
        when(() => repo.getProfile()).thenAnswer((_) async => const Right(me)),
    build: build,
    act: (cubit) => cubit.load(),
    expect: () => [ready],
  );

  blocTest<ProfileCubit, ProfileState>(
    'fails the first load',
    setUp: () =>
        when(() => repo.getProfile())
            .thenAnswer((_) async => const Left(ServerFailure())),
    build: build,
    act: (cubit) => cubit.load(),
    expect: () => [const ProfileState(status: ProfileStatus.failure)],
  );

  blocTest<ProfileCubit, ProfileState>(
    'shows the cached profile first, then the fresh one',
    setUp: () {
      when(() => repo.cachedProfile()).thenAnswer((_) async => cachedMe);
      when(() => repo.getProfile()).thenAnswer((_) async => const Right(me));
    },
    build: build,
    act: (cubit) => cubit.load(),
    expect: () => [ready.copyWith(profile: cachedMe), ready],
  );

  blocTest<ProfileCubit, ProfileState>(
    'offline keeps the cached profile on screen',
    setUp: () {
      when(() => repo.cachedProfile()).thenAnswer((_) async => me);
      when(() => repo.getProfile())
          .thenAnswer((_) async => const Left(NetworkFailure()));
    },
    build: build,
    act: (cubit) => cubit.load(),
    expect: () => [ready],
  );

  blocTest<ProfileCubit, ProfileState>(
    'offline with nothing cached waits for the connection, no error',
    setUp: () =>
        when(() => repo.getProfile())
            .thenAnswer((_) async => const Left(NetworkFailure())),
    build: build,
    act: (cubit) => cubit.load(),
    expect: () => [const ProfileState(status: ProfileStatus.offline)],
  );

  group('save', () {
    blocTest<ProfileCubit, ProfileState>(
      'needs a name',
      build: build,
      seed: () => ready,
      act: (cubit) =>
          cubit.save(const ProfileDraft(displayName: '  ', username: 'x')),
      expect: () => [ready.copyWith(saveError: ProfileSaveError.nameMissing)],
      verify: (_) => verifyNever(() => repo.updateProfile(any())),
    );

    blocTest<ProfileCubit, ProfileState>(
      'checks a changed username, not an unchanged old one',
      setUp: () =>
          when(() => repo.updateProfile(any()))
              .thenAnswer((_) async => const Right(me)),
      build: build,
      seed: () => ready,
      act: (cubit) async {
        await cubit.save(
          const ProfileDraft(displayName: 'Sebas', username: 'no spaces'),
        );
        await cubit.save(
          const ProfileDraft(displayName: 'Sebastián', username: 'old-name'),
        );
      },
      verify: (cubit) {
        verify(
          () => repo.updateProfile(
            const ProfileDraft(displayName: 'Sebastián', username: 'old-name'),
          ),
        ).called(1);
        expect(cubit.state.saveCount, 1);
      },
    );

    blocTest<ProfileCubit, ProfileState>(
      'reports a taken username',
      setUp: () =>
          when(() => repo.updateProfile(any()))
              .thenAnswer((_) async => const Left(UsernameTakenFailure())),
      build: build,
      seed: () => ready,
      act: (cubit) =>
          cubit.save(const ProfileDraft(displayName: 'S', username: 'ana')),
      expect: () => [
        ready.copyWith(saving: true),
        ready.copyWith(saveError: ProfileSaveError.usernameTaken),
      ],
    );
  });

  blocTest<ProfileCubit, ProfileState>(
    'a failed color change rolls back',
    setUp: () =>
        when(() => repo.setColor('#6A62B8'))
            .thenAnswer((_) async => const Left(ServerFailure())),
    build: build,
    seed: () => ready,
    act: (cubit) => cubit.setColor('#6A62B8'),
    expect: () => [
      ready.copyWith(profile: me.copyWith(color: '#6A62B8')),
      ready.copyWith(updateFailed: 1),
    ],
  );

  blocTest<ProfileCubit, ProfileState>(
    'calendar visibility flips at once',
    setUp: () =>
        when(() => repo.setCalendarPublic(value: true))
            .thenAnswer((_) async => const Right(unit)),
    build: build,
    seed: () => ready,
    act: (cubit) => cubit.setCalendarPublic(value: true),
    expect: () => [ready.copyWith(profile: me.copyWith(calendarPublic: true))],
  );

  blocTest<ProfileCubit, ProfileState>(
    'who sees my activity changes at once and rolls back on failure',
    setUp: () =>
        when(() => repo.setActivityVisibility(ActivityVisibility.details))
            .thenAnswer((_) async => const Left(ServerFailure())),
    build: build,
    seed: () => ready,
    act: (cubit) => cubit.setActivityVisibility(ActivityVisibility.details),
    expect: () => [
      ready.copyWith(
        profile: me.copyWith(activityVisibility: ActivityVisibility.details),
      ),
      ready.copyWith(profile: me, updateFailed: 1),
    ],
  );

  group('deleteAccount', () {
    blocTest<ProfileCubit, ProfileState>(
      'goes from deleting to deleted',
      setUp: () =>
          when(() => repo.deleteAccount())
              .thenAnswer((_) async => const Right(unit)),
      build: build,
      seed: () => ready,
      act: (cubit) => cubit.deleteAccount(),
      expect: () => [
        ready.copyWith(deletion: AccountDeletion.deleting),
        ready.copyWith(deletion: AccountDeletion.deleted),
      ],
    );

    blocTest<ProfileCubit, ProfileState>(
      'reports a failure and can try again',
      setUp: () =>
          when(() => repo.deleteAccount())
              .thenAnswer((_) async => const Left(ServerFailure())),
      build: build,
      seed: () => ready,
      act: (cubit) async {
        await cubit.deleteAccount();
        await cubit.deleteAccount();
      },
      expect: () => [
        ready.copyWith(deletion: AccountDeletion.deleting),
        ready.copyWith(deletion: AccountDeletion.failed),
        ready.copyWith(deletion: AccountDeletion.deleting),
        ready.copyWith(deletion: AccountDeletion.failed),
      ],
      verify: (_) => verify(() => repo.deleteAccount()).called(2),
    );

    blocTest<ProfileCubit, ProfileState>(
      'ignores a second tap while deleting',
      setUp: () =>
          when(() => repo.deleteAccount())
              .thenAnswer((_) async => const Right(unit)),
      build: build,
      seed: () => ready.copyWith(deletion: AccountDeletion.deleting),
      act: (cubit) => cubit.deleteAccount(),
      expect: () => <ProfileState>[],
      verify: (_) => verifyNever(() => repo.deleteAccount()),
    );
  });
}
