import 'dart:async';

import 'package:dartz/dartz.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kairotasks/core/errors/failures.dart';
import 'package:kairotasks/core/network/reachability.dart';
import 'package:kairotasks/core/session/people_changes.dart';
import 'package:kairotasks/features/feed/domain/entities/feed_item.dart';
import 'package:kairotasks/features/feed/domain/entities/reaction.dart';
import 'package:kairotasks/features/feed/domain/repositories/feed_repository.dart';
import 'package:kairotasks/features/feed/presentation/bloc/feed_bloc.dart';

/// A server with a list of ids, newest first, in pages of [size].
class _FakeFeed implements FeedRepository {
  List<String> server = [];
  int size = 2;
  FeedPage? kept;
  Failure? failure;
  Completer<void>? hold;
  bool answered = true;
  int listeners = 0;
  late final newsController = StreamController<void>.broadcast(
    onListen: () => listeners++,
    onCancel: () => listeners--,
  );

  Map<String, CardReactions> reactions = {};
  final sent = <(ReactionTarget, ReactionKind?)>[];

  FeedItem item(String id) => DayItem(
    id: id,
    actor: FeedActor(id: id.split('-').first),
    at: DateTime(2026, 12, 31),
    day: DateTime(2026, 12, 31),
    tasks: 1,
    goals: 0,
    reactions: reactions[id] ?? const CardReactions(),
  );

  @override
  Future<void> react(ReactionTarget target, ReactionKind? kind) async {
    sent.add((target, kind));
    _reacted.add((target, kind));
  }

  final _reacted =
      StreamController<(ReactionTarget, ReactionKind?)>.broadcast();
  @override
  Stream<(ReactionTarget, ReactionKind?)> get reacted => _reacted.stream;
  @override
  Future<Either<Failure, Reactors>> reactors(ReactionTarget target) async =>
      const Right(Reactors([]));

  @override
  Future<Either<Failure, FeedPage>> page({
    FeedCursor? after,
    int limit = FeedRepository.pageSize,
  }) async {
    final ids = [...server];
    await hold?.future;
    if (failure case final f?) return Left(f);
    final start = after == null ? 0 : ids.indexOf(after.id) + 1;
    final rows = ids.skip(start).take(size).toList();
    return Right(
      FeedPage(
        rows.map(item).toList(),
        next: start + rows.length < ids.length
            ? FeedCursor('', rows.last)
            : null,
      ),
    );
  }

  @override
  Future<FeedPage?> stored() async => kept;
  @override
  Stream<void> news() => newsController.stream;
  @override
  Future<void> forgetStored() async => kept = null;
  @override
  Future<bool> shareHintAnswered() async => answered;
  @override
  Future<void> answerShareHint() async => answered = true;
}

void main() {
  late _FakeFeed feed;
  late PeopleChanges people;
  late FeedBloc bloc;

  setUp(() {
    Reachability.instance.reset();
    feed = _FakeFeed()..server = ['ana-3', 'leo-2', 'ana-1'];
    people = PeopleChanges();
    bloc = FeedBloc(feed, people);
    addTearDown(bloc.close);
  });

  List<String> shown() => [for (final i in bloc.state.items) i.id];
  Future<void> send(FeedEvent event) async {
    bloc.add(event);
    await pumpEventQueue();
  }

  test('shows the stored page first, then the server one', () async {
    feed
      ..kept = FeedPage([feed.item('ana-1')])
      ..hold = Completer();
    await send(const FeedOpened(atTop: true));
    expect(shown(), ['ana-1']);
    expect(bloc.state.fromDevice, isTrue);

    feed.hold!.complete();
    await pumpEventQueue();
    expect(shown(), ['ana-3', 'leo-2']);
    expect(bloc.state.fromDevice, isFalse);
  });

  test(
    'offline keeps the stored page, and says so when there is none',
    () async {
      feed.failure = const NetworkFailure();
      await send(const FeedOpened(atTop: true));
      expect(bloc.state.status, FeedStatus.offline);

      feed.kept = FeedPage([feed.item('ana-1')]);
      await send(const FeedOpened(atTop: true));
      expect(bloc.state.status, FeedStatus.ready);
      expect(shown(), ['ana-1']);

      // Back online the stored page gives way without asking.
      feed.failure = null;
      Reachability.instance
        ..setConnected(value: false)
        ..setConnected(value: true);
      await pumpEventQueue();
      expect(shown(), ['ana-3', 'leo-2']);
    },
  );

  test('a server error on the first load can be retried', () async {
    feed.failure = const ServerFailure(message: 'no');
    await send(const FeedOpened(atTop: true));
    expect(bloc.state.status, FeedStatus.failure);
    feed.failure = null;
    await send(const FeedRefreshed());
    expect(shown(), ['ana-3', 'leo-2']);
  });

  test('pages follow each other without repeats, until the end', () async {
    await send(const FeedOpened(atTop: true));
    // Two reads near the end ask once.
    bloc.add(const FeedEndReached());
    await send(const FeedEndReached());
    expect(shown(), ['ana-3', 'leo-2', 'ana-1']);
    expect(bloc.state.next, isNull);
    await send(const FeedEndReached());
    expect(shown(), ['ana-3', 'leo-2', 'ana-1']);
  });

  test('a next page that fails waits for a retry', () async {
    await send(const FeedOpened(atTop: true));
    feed.failure = const NetworkFailure();
    await send(const FeedEndReached());
    expect(bloc.state.more, FeedMore.failed);
    expect(shown(), ['ana-3', 'leo-2']);
    feed.failure = null;
    await send(const FeedEndReached());
    expect(bloc.state.more, FeedMore.idle);
    expect(shown(), hasLength(3));
  });

  test('news never move the list until they are asked for', () async {
    await send(const FeedOpened(atTop: true));
    feed.server = ['leo-4', ...feed.server];
    feed.newsController.add(null);
    await pumpEventQueue();
    expect(bloc.state.hasNews, isTrue);
    expect(shown(), ['ana-3', 'leo-2']);

    final done = Completer<void>();
    await send(FeedRefreshed(done));
    expect(done.isCompleted, isTrue);
    expect(bloc.state.hasNews, isFalse);
    expect(shown(), ['leo-4', 'ana-3']);
  });

  test('coming back in the middle of the list, what is new waits', () async {
    await send(const FeedOpened(atTop: true));
    await send(const FeedOpened(atTop: false));
    expect(bloc.state.hasNews, isFalse);
    feed.server = ['leo-4', ...feed.server];
    await send(const FeedOpened(atTop: false));
    expect(shown(), ['ana-3', 'leo-2']);
    expect(bloc.state.hasNews, isTrue);
    await send(const FeedOpened(atTop: true));
    expect(shown(), ['leo-4', 'ana-3']);
  });

  test('listens only while it is on screen', () async {
    await send(const FeedOpened(atTop: true));
    await send(const FeedOpened(atTop: true));
    expect(feed.listeners, 1);
    await send(const FeedClosed());
    expect(feed.listeners, 0);
    await send(const FeedOpened(atTop: true));
    expect(feed.listeners, 1);
  });

  test('after a block their cards leave, with the rest in place', () async {
    await send(const FeedOpened(atTop: true));
    await send(const FeedEndReached());
    feed.server = ['leo-2', 'mia-1', 'mia-0'];
    people.notify();
    await pumpEventQueue();
    // As many as there were, from more than one page.
    expect(shown(), ['leo-2', 'mia-1', 'mia-0']);
  });

  test('a block without an answer yet takes the cards away with the next '
      'one', () async {
    await send(const FeedOpened(atTop: true));
    feed
      ..failure = const NetworkFailure()
      ..server = ['leo-2'];
    people.notify();
    await pumpEventQueue();
    feed.failure = null;
    await send(const FeedOpened(atTop: false));
    expect(shown(), ['leo-2']);
  });

  test('a page asked for before a refresh is dropped', () async {
    await send(const FeedOpened(atTop: true));
    final slow = feed.hold = Completer();
    bloc.add(const FeedEndReached());
    await pumpEventQueue();
    feed
      ..hold = null
      ..server = ['leo-9'];
    await send(const FeedRefreshed());
    slow.complete();
    await pumpEventQueue();
    expect(shown(), ['leo-9']);
    expect(bloc.state.more, FeedMore.idle);
  });

  test('offers to share more until it is answered', () async {
    feed.answered = false;
    await send(const FeedOpened(atTop: true));
    expect(bloc.state.offerSharing, isTrue);
    await send(const FeedShareHintAnswered());
    expect(bloc.state.offerSharing, isFalse);
    expect(feed.answered, isTrue);
  });

  test('my reaction shows at once, only on its card', () async {
    bloc.add(const FeedOpened(atTop: true));
    await pumpEventQueue();
    final target = bloc.state.items.first.target;
    bloc.add(FeedReacted(target, ReactionKind.love));
    await pumpEventQueue();
    expect(bloc.state.items.map((i) => i.reactions.mine), [
      ReactionKind.love,
      null,
    ]);
    expect(feed.sent, [(target, ReactionKind.love)]);
  });

  test("others' reactions come in without calling it news", () async {
    bloc.add(const FeedOpened(atTop: true));
    await pumpEventQueue();
    feed.reactions = {'ana-3': const CardReactions(others: 2)};
    bloc.add(const FeedOpened(atTop: false));
    await pumpEventQueue();
    expect(bloc.state.items.first.reactions.others, 2);
    expect(bloc.state.hasNews, isFalse);
  });
}
