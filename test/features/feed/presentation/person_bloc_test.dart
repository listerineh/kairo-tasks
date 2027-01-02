import 'dart:async';

import 'package:dartz/dartz.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kairotasks/core/errors/failures.dart';
import 'package:kairotasks/core/network/reachability.dart';
import 'package:kairotasks/core/session/people_changes.dart';
import 'package:kairotasks/features/feed/domain/entities/feed_item.dart';
import 'package:kairotasks/features/feed/domain/entities/person.dart';
import 'package:kairotasks/features/feed/domain/entities/reaction.dart';
import 'package:kairotasks/features/feed/domain/repositories/feed_repository.dart';
import 'package:kairotasks/features/feed/domain/repositories/person_repository.dart';
import 'package:kairotasks/features/feed/presentation/bloc/feed_bloc.dart'
    show FeedMore;
import 'package:kairotasks/features/feed/presentation/bloc/person_bloc.dart';

/// A server with the ids of one person, newest first, in pages of two.
class _FakePeople implements PersonRepository {
  List<String>? server = ['a3', 'a2', 'a1'];
  Set<String> hidden = {};
  PersonPage? kept;
  Failure? failure;
  Completer<void>? hold;
  final reacted = <(String, ReactionTarget, ReactionKind?)>[];

  PersonPage pageOf(List<String> ids, {FeedCursor? next, int? streak}) =>
      PersonPage(
        FeedPage([
          for (final id in ids)
            TaskItem(
              id: id,
              actor: const FeedActor(id: 'ana'),
              at: DateTime(2027),
              day: DateTime(2027),
              title: id,
            ),
        ], next: next),
        person: streak == null
            ? null
            : Person(
                streak: streak,
                weekTasks: 1,
                activity: const TotalsOnly(),
              ),
        unseen: hidden.intersection(ids.toSet()),
      );

  @override
  Future<PersonPage?> stored(String id) async => kept;

  @override
  Future<Either<Failure, PersonPage?>> page(
    String id, {
    FeedCursor? after,
  }) async {
    final ids = server;
    await hold?.future;
    if (failure case final f?) return Left(f);
    if (ids == null) return const Right(null);
    final start = after == null ? 0 : ids.indexOf(after.id) + 1;
    final rows = ids.skip(start).take(2).toList();
    return Right(
      pageOf(
        rows,
        streak: after == null ? 12 : null,
        next: start + rows.length < ids.length
            ? FeedCursor('', rows.last)
            : null,
      ),
    );
  }

  @override
  Future<void> react(
    String id,
    ReactionTarget target,
    ReactionKind? kind,
  ) async => reacted.add((id, target, kind));

  @override
  Future<Either<Failure, FeedPage?>> photos(String id, {FeedCursor? after}) =>
      throw UnimplementedError();

  @override
  Future<void> forgetStored() async => kept = null;
}

void main() {
  late _FakePeople repo;
  late PeopleChanges people;
  late PersonBloc bloc;

  setUp(() {
    Reachability.instance.reset();
    repo = _FakePeople();
    people = PeopleChanges();
    bloc = PersonBloc(repo, people);
    addTearDown(bloc.close);
  });

  List<String> shown() => [for (final i in bloc.state.items) i.id];
  Future<void> send(PersonEvent event) async {
    bloc.add(event);
    await pumpEventQueue();
  }

  test('shows the stored profile first, then the server one', () async {
    repo
      ..kept = repo.pageOf(['a1'], streak: 3)
      ..hold = Completer();
    await send(const PersonOpened('ana'));
    expect(shown(), ['a1']);
    expect(bloc.state.person!.streak, 3);
    repo.hold!.complete();
    await pumpEventQueue();
    expect(shown(), ['a3', 'a2']);
    expect(bloc.state.person!.streak, 12);
  });

  test(
    'offline keeps the stored one, and says so when there is none',
    () async {
      repo.failure = const NetworkFailure();
      await send(const PersonOpened('ana'));
      expect(bloc.state.status, PersonStatus.offline);

      repo.failure = null;
      Reachability.instance
        ..setConnected(value: false)
        ..setConnected(value: true);
      await pumpEventQueue();
      expect(shown(), ['a3', 'a2']);

      repo.failure = const NetworkFailure();
      await send(const PersonRefreshed());
      expect(bloc.state.status, PersonStatus.ready);
    },
  );

  test('a server error can be retried', () async {
    repo.failure = const ServerFailure(message: 'no');
    await send(const PersonOpened('ana'));
    expect(bloc.state.status, PersonStatus.failure);
    repo.failure = null;
    final done = Completer<void>();
    await send(PersonRefreshed(done));
    expect(done.isCompleted, isTrue);
    expect(shown(), ['a3', 'a2']);
  });

  test('someone with no profile for me', () async {
    repo
      ..kept = repo.pageOf(['a1'], streak: 3)
      ..server = null;
    await send(const PersonOpened('ana'));
    expect(bloc.state.status, PersonStatus.gone);
    expect(shown(), isEmpty);
    expect(bloc.state.person, isNull);
  });

  test('pages follow each other, and the person stays', () async {
    repo.hidden = {'a3', 'a1'};
    await send(const PersonOpened('ana'));
    bloc.add(const PersonEndReached());
    await send(const PersonEndReached());
    expect(shown(), ['a3', 'a2', 'a1']);
    expect(bloc.state.next, isNull);
    expect(bloc.state.person!.streak, 12);
    expect(bloc.state.unseen, {'a3', 'a1'});

    // A new one on top moves nobody who was reading below.
    repo.server = ['a4', 'a3', 'a2', 'a1'];
    await send(const PersonRefreshed());
    expect(shown(), ['a4', 'a3', 'a2', 'a1']);
    expect(bloc.state.unseen, {'a3', 'a1'});
  });

  test('a next page that fails waits for a retry', () async {
    await send(const PersonOpened('ana'));
    repo.failure = const NetworkFailure();
    await send(const PersonEndReached());
    expect(bloc.state.more, FeedMore.failed);
    repo.failure = null;
    await send(const PersonEndReached());
    expect(bloc.state.more, FeedMore.idle);
    expect(shown(), hasLength(3));
  });

  test('a reaction shows at once, also on an answer from before it', () async {
    await send(const PersonOpened('ana'));
    repo.hold = Completer();
    await send(const PersonRefreshed());
    const target = ActivityTarget('a3');
    await send(const PersonReacted(target, ReactionKind.cheer));
    expect(bloc.state.items.first.reactions.mine, ReactionKind.cheer);
    repo.hold!.complete();
    await pumpEventQueue();
    expect(bloc.state.items.first.reactions.mine, ReactionKind.cheer);
    expect(repo.reacted, [('ana', target, ReactionKind.cheer)]);
  });

  test('a block on another screen reads it again, or closes it', () async {
    await send(const PersonOpened('ana'));
    repo.server = null;
    people.notify();
    await pumpEventQueue();
    expect(bloc.state.status, PersonStatus.gone);
  });

  test('what I may no longer see does not stay without connection', () async {
    await send(const PersonOpened('ana'));
    repo.failure = const NetworkFailure();
    people.notify();
    await pumpEventQueue();
    expect(bloc.state.status, PersonStatus.offline);
    expect(shown(), isEmpty);
  });
}
