import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:kairotasks/core/cache/json_cache.dart';
import 'package:kairotasks/core/errors/exceptions.dart';
import 'package:kairotasks/core/errors/failures.dart';
import 'package:kairotasks/core/network/reachability.dart';
import 'package:kairotasks/features/feed/data/datasources/feed_remote_datasource.dart';
import 'package:kairotasks/features/feed/data/datasources/reaction_outbox.dart';
import 'package:kairotasks/features/feed/data/models/feed_row.dart';
import 'package:kairotasks/features/feed/data/repositories/feed_repository_impl.dart';
import 'package:kairotasks/features/feed/domain/entities/feed_item.dart';
import 'package:kairotasks/features/feed/domain/entities/reaction.dart';
import 'package:kairotasks/features/feed/domain/repositories/feed_repository.dart';
import 'package:kairotasks/features/photos/domain/repositories/photo_repository.dart';
import 'package:mocktail/mocktail.dart';

import '../../../helpers/mocks.dart';
import '../../../helpers/test_database.dart';

class _MockPhotos extends Mock implements PhotoRepository {}

class _FakeRemote implements FeedRemoteDataSource {
  List<Map<String, dynamic>> rows = [];
  Exception? error;
  final asked = <(FeedCursor?, int)>[];

  /// Runs while the server is answering.
  Future<void> Function()? meanwhile;

  @override
  Future<List<Map<String, dynamic>>> page(FeedCursor? after, int limit) async {
    asked.add((after, limit));
    final answer = rows;
    await meanwhile?.call();
    if (error case final e?) throw e;
    return answer;
  }

  @override
  Stream<void> news(String me) => Stream.value(null);

  /// What arrived, as `target kind`.
  final reacted = <String>[];
  Exception? reactError;
  Completer<void>? holdReaction;

  @override
  Future<void> react(Map<String, dynamic> target, String? kind) async {
    await holdReaction?.future;
    if (reactError case final e?) throw e;
    reacted.add('${target.values.join(' ')} $kind');
  }

  @override
  Future<Map<String, dynamic>> reactors(Map<String, dynamic> target) async {
    if (error case final e?) throw e;
    return {
      'more': 2,
      'people': [
        {'id': 'me', 'username': 'yo', 'display_name': 'Yo', 'kind': 'love'},
        {'id': 'luis', 'username': 'luis', 'kind': 'from_the_future'},
      ],
    };
  }
}

Map<String, dynamic> row(
  String id,
  String kind, {
  String actor = 'ana',
  Map<String, dynamic> more = const {},
}) => {
  'id': id,
  'kind': kind,
  'actor_id': actor,
  'actor_username': 'ana',
  'actor_display_name': 'Ana Torres',
  'actor_avatar_url': null,
  'actor_color': '#C26A3D',
  'occurred_at': '2026-12-31T15:00:00.123456+00:00',
  'day': '2026-12-31',
  ...more,
};

void main() {
  late _FakeRemote remote;
  late _MockPhotos photos;
  late FeedRepositoryImpl repo;

  setUp(() {
    Reachability.instance.reset();
    final db = testDatabase();
    addTearDown(db.close);
    remote = _FakeRemote();
    photos = _MockPhotos();
    when(() => photos.prepareSources(any())).thenAnswer((_) async {});
    repo = FeedRepositoryImpl(
      remote,
      FakeCurrentUser(),
      JsonCache(db),
      photos,
      ReactionOutbox(db),
    );
  });

  Future<FeedPage> page({FeedCursor? after, int limit = 30}) async =>
      (await repo.page(
        after: after,
        limit: limit,
      )).getOrElse(() => throw StateError('failed'));

  test('each kind of row becomes its card', () async {
    remote.rows = [
      row(
        'a',
        'task',
        more: {
          'title': 'Regar las plantas',
          'goal_title': 'Casa bonita',
          'photo_path': 'ana/t/p.jpg',
          'thumb_path': 'ana/t/t.jpg',
          'photo_width': 1280,
          'photo_height': 960,
        },
      ),
      row('b', 'goal', more: {'goal_title': 'Correr 5K'}),
      row('c', 'streak', actor: 'me', more: {'streak_days': 30}),
      row('d', 'day', more: {'tasks': 5, 'goals': 1}),
    ];
    final items = (await page()).items;

    final task = items[0] as TaskItem;
    expect(task.title, 'Regar las plantas');
    expect(task.goalTitle, 'Casa bonita');
    expect(task.taskId, isNull);
    expect(task.photo!.path, 'ana/t/p.jpg');
    expect(task.actor.name, 'Ana Torres');
    expect(task.actor.firstName, 'Ana');
    expect(task.actor.isMe, isFalse);
    expect(task.at.isUtc, isFalse);
    expect((items[1] as GoalItem).title, 'Correr 5K');
    expect((items[2] as StreakItem).days, 30);
    expect(items[2].actor.isMe, isTrue);
    expect((items[3] as DayItem).tasks, 5);
    expect((items[3] as DayItem).goals, 1);
    // One request for the links of the whole page.
    verify(() => photos.prepareSources(['ana/t/p.jpg'])).called(1);
  });

  test('a kind from a newer server is skipped, and the next page starts '
      'after it', () async {
    remote.rows = [
      row('a', 'day', more: {'tasks': 1, 'goals': 0}),
      row('b', 'comment'),
    ];
    final first = await page(limit: 2);
    expect(first.items.map((i) => i.id), ['a']);
    // As the server wrote it: rounding it would repeat or skip a row.
    expect(
      first.next,
      const FeedCursor('2026-12-31T15:00:00.123456+00:00', 'b'),
    );
    await page(after: first.next, limit: 2);
    expect(remote.asked.last, (first.next, 2));
  });

  test('a short page is the last one', () async {
    remote.rows = [row('a', 'day')];
    expect((await page()).next, isNull);
  });

  test('keeps only the first page on the device', () async {
    expect(await repo.stored(), isNull);
    remote.rows = [
      row('a', 'day', more: {'tasks': 1}),
    ];
    final first = await page();
    remote.rows = [row('b', 'day')];
    await page(after: const FeedCursor('x', 'a'));
    expect((await repo.stored())!.items, first.items);
  });

  test('a failure keeps what is stored', () async {
    remote.rows = [row('a', 'day')];
    await page();
    remote.error = const NetworkException();
    final result = await repo.page();
    expect(result.fold((f) => f, (_) => null), isA<NetworkFailure>());
    expect((await repo.stored())!.items, hasLength(1));
  });

  test('after a block nothing stored stays, not even an answer on its '
      'way', () async {
    remote.rows = [row('a', 'day')];
    await page();
    await repo.forgetStored();
    expect(await repo.stored(), isNull);

    remote.meanwhile = repo.forgetStored;
    await page();
    expect(await repo.stored(), isNull);
  });

  test('the sharing card is answered once', () async {
    expect(await repo.shareHintAnswered(), isFalse);
    await repo.answerShareHint();
    expect(await repo.shareHintAnswered(), isTrue);
  });

  group('reactions', () {
    const plants = ActivityTarget('a');
    final today = DayTarget('ana', DateTime(2026, 12, 31));
    final rows = [
      row(
        'a',
        'task',
        more: {
          'title': 'Regar',
          'reactions': {
            'others': 4,
            'kinds': ['love', 'sparkles', 'paw'],
            'name': 'Luis',
          },
        },
      ),
      row('d', 'day', more: {'tasks': 5, 'my_reaction': 'rest'}),
    ];

    Future<List<ReactionKind?>> mine([Future<FeedPage?>? from]) async => [
      for (final i in (await (from ?? page()))!.items) i.reactions.mine,
    ];
    Future<void> settle() => pumpEventQueue(times: 60);

    test('a card comes with what I may see, and an unknown one is a paw', () {
      final item = feedPageFrom(rows, me: 'me', limit: 30).items.first;
      expect(
        item.reactions,
        const CardReactions(
          others: 4,
          kinds: [ReactionKind.love, ReactionKind.paw],
          name: 'Luis',
        ),
      );
    });

    test('is sent with the card it belongs to', () async {
      await repo.react(plants, ReactionKind.cheer);
      await repo.react(today, ReactionKind.power);
      await settle();
      expect(remote.reacted, ['a cheer', 'ana 2026-12-31 power']);
    });

    test('offline it stays over the stored page and every new one, and only '
        'the last choice is sent', () async {
      remote.rows = rows;
      await page();
      remote.reactError = const NetworkException();
      await repo.react(plants, ReactionKind.paw);
      await repo.react(plants, ReactionKind.love);
      await repo.react(today, null);
      await settle();
      expect(await mine(repo.stored()), [ReactionKind.love, null]);
      expect(await mine(), [ReactionKind.love, null]);

      remote.reactError = null;
      Reachability.instance
        ..reportUnreachable()
        ..reportReached();
      await settle();
      expect(remote.reacted, ['a love', 'ana 2026-12-31 null']);
    });

    test(
      'chosen and sent while a page is on its way, it is not lost',
      () async {
        remote
          ..rows = rows
          ..meanwhile = () async {
            await repo.react(plants, ReactionKind.power);
            await settle();
          };
        expect(await mine(), [ReactionKind.power, ReactionKind.rest]);
        expect(remote.reacted, ['a power']);
        expect(await mine(repo.stored()), [
          ReactionKind.power,
          ReactionKind.rest,
        ]);
      },
    );

    test('changed while the first is being sent, the last one wins', () async {
      remote.holdReaction = Completer();
      await repo.react(plants, ReactionKind.paw);
      await settle();
      await repo.react(plants, null);
      remote.holdReaction!.complete();
      await settle();
      expect(remote.reacted, ['a paw', 'a null']);
    });

    test('one that the server rejects is dropped and the rest go on', () async {
      remote.reactError = const ServerException(message: 'no', code: 'KR002');
      await repo.react(plants, ReactionKind.paw);
      await settle();
      remote
        ..reactError = null
        ..rows = rows;
      await repo.react(today, ReactionKind.paw);
      await settle();
      expect(remote.reacted, ['ana 2026-12-31 paw']);
      expect((await mine()).first, isNull);
    });

    test('says who, and how many more', () async {
      final all = (await repo.reactors(plants))
          .getOrElse(() => throw StateError('failed'));
      expect(all.more, 2);
      expect(all.people.map((r) => (r.person.name, r.kind)), [
        ('Yo', ReactionKind.love),
        ('@luis', ReactionKind.paw),
      ]);
      expect(all.people.first.person.isMe, isTrue);
      remote.error = const NetworkException();
      expect((await repo.reactors(plants)).isLeft(), isTrue);
    });
  });
}
