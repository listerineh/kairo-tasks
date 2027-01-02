import 'package:dartz/dartz.dart' show Right;
import 'package:flutter_test/flutter_test.dart';
import 'package:kairotasks/core/cache/json_cache.dart';
import 'package:kairotasks/core/errors/exceptions.dart';
import 'package:kairotasks/core/errors/failures.dart';
import 'package:kairotasks/core/network/reachability.dart';
import 'package:kairotasks/features/feed/data/datasources/person_remote_datasource.dart';
import 'package:kairotasks/features/feed/data/datasources/reaction_outbox.dart';
import 'package:kairotasks/features/feed/data/models/feed_row.dart';
import 'package:kairotasks/features/feed/data/repositories/person_repository_impl.dart';
import 'package:kairotasks/features/feed/domain/entities/person.dart';
import 'package:kairotasks/features/feed/domain/entities/reaction.dart';
import 'package:kairotasks/features/feed/domain/repositories/feed_repository.dart';
import 'package:kairotasks/features/feed/domain/repositories/person_repository.dart';
import 'package:kairotasks/features/photos/domain/repositories/photo_repository.dart';
import 'package:mocktail/mocktail.dart';

import '../../../helpers/mocks.dart';
import '../../../helpers/test_database.dart';

class _MockPhotos extends Mock implements PhotoRepository {}

class _MockFeed extends Mock implements FeedRepository {}

class _FakeRemote implements PersonRemoteDataSource {
  Map<String, dynamic>? answer;
  List<dynamic>? photoRows;
  Exception? error;
  Future<void> Function()? meanwhile;
  final asked = <(String, FeedCursor?, int)>[];

  @override
  Future<Map<String, dynamic>?> page(
    String id,
    FeedCursor? after,
    int limit,
  ) async {
    asked.add((id, after, limit));
    final now = answer;
    await meanwhile?.call();
    if (error case final e?) throw e;
    return now;
  }

  @override
  Future<List<dynamic>?> photos(String id, FeedCursor? after, int limit) async {
    asked.add((id, after, limit));
    if (error case final e?) throw e;
    return photoRows;
  }
}

Map<String, dynamic> row(String id, [Map<String, dynamic> more = const {}]) => {
  'id': id,
  'kind': 'task',
  'actor_id': 'ana',
  'actor_username': 'ana',
  'occurred_at': '2027-01-01T15:00:00.123456+00:00',
  'day': '2027-01-01',
  'title': 'Regar las plantas',
  ...more,
};

const photo = {
  'photo_path': 'ana/t/p.jpg',
  'thumb_path': 'ana/t/t.jpg',
  'photo_width': 1280,
  'photo_height': 960,
};

Map<String, dynamic> totals([Map<String, dynamic>? days]) => {
  'streak': {'current': 12, 'best': 20},
  'week': {'tasks': 9, 'goals': 1},
  'year': {'tasks': 3, 'goals': 0},
  ...?days,
};

final shared = totals({
  'today': '2027-01-01',
  'week_days': [
    for (var i = 0; i < 7; i++)
      {
        'day': DateTime.utc(
          2026,
          12,
          28 + i,
        ).toIso8601String().substring(0, 10),
        'tasks': i,
        'goals': 0,
      },
  ],
  'photos': 18,
  'last_photos': [row('p', photo)],
});

void main() {
  late _FakeRemote remote;
  late _MockPhotos photos;
  late _MockFeed feed;
  late ReactionOutbox outbox;
  late PersonRepositoryImpl repo;

  setUpAll(() => registerFallbackValue(const ActivityTarget('')));

  setUp(() {
    Reachability.instance.reset();
    final db = testDatabase();
    addTearDown(db.close);
    remote = _FakeRemote();
    photos = _MockPhotos();
    feed = _MockFeed();
    outbox = ReactionOutbox(db);
    when(() => photos.prepareSources(any())).thenAnswer((_) async {});
    when(() => feed.react(any(), any())).thenAnswer((_) async {});
    repo = PersonRepositoryImpl(
      remote,
      FakeCurrentUser(),
      JsonCache(db),
      photos,
      outbox,
      feed,
    );
  });

  Future<PersonPage?> open(String id) async =>
      (await repo.page(id)).getOrElse(() => throw StateError('failed'));

  test('a friend who shares: days, photos and activity', () async {
    remote.answer = {
      'items': [row('a', photo), row('b')],
      'totals': shared,
    };
    final page = (await open('ana'))!;
    expect(page.activity.items.map((i) => i.id), ['a', 'b']);
    expect(page.person!.streak, 12);
    expect(page.person!.weekTasks, 9);
    final activity = page.person!.activity as SharedActivity;
    expect(activity.today, DateTime(2027));
    expect(activity.week.first, WeekDay(DateTime(2026, 12, 28), 0));
    expect(activity.week, hasLength(7));
    expect(activity.photos, 18);
    expect(activity.lastPhotos.single.photo!.path, 'ana/t/p.jpg');
    expect(page.unseen, isEmpty);
    verify(() => photos.prepareSources(['ana/t/p.jpg'])).called(1);
  });

  test('a friend who shares nothing: only the totals', () async {
    remote.answer = {'items': <Object>[], 'totals': totals()};
    final person = (await open('ana'))!.person!;
    expect(person.streak, 12);
    expect(person.activity, const TotalsOnly());
  });

  test('mine says which ones my friends do not get', () async {
    remote.answer = {
      'items': [
        row('a', {'shared': true}),
        row('b', {'shared': false}),
      ],
      'totals': shared,
    };
    expect((await open('me'))!.unseen, {'b'});
  });

  test('the first page is kept, the next ones are not', () async {
    remote.answer = {
      'items': [row('a')],
      'totals': shared,
    };
    expect(await repo.stored('ana'), isNull);
    await open('ana');
    remote.answer = {
      'items': [row('b')],
      'totals': null,
    };
    await repo.page('ana', after: const FeedCursor('x', 'a'));
    final stored = (await repo.stored('ana'))!;
    expect(stored.activity.items.single.id, 'a');
    expect(stored.person!.streak, 12);
  });

  test('without connection the stored one is still there', () async {
    remote.answer = {
      'items': [row('a')],
      'totals': shared,
    };
    await open('ana');
    remote.error = const NetworkException(message: 'offline');
    expect(
      (await repo.page('ana')).swap().getOrElse(() => throw StateError('ok')),
      isA<NetworkFailure>(),
    );
    expect(await repo.stored('ana'), isNotNull);
  });

  test('someone with no profile for me loses the stored one', () async {
    remote.answer = {
      'items': [row('a')],
      'totals': shared,
    };
    await open('ana');
    remote.answer = null;
    expect(await open('ana'), isNull);
    expect(await repo.stored('ana'), isNull);
  });

  test('keeps the last twenty, and always mine', () async {
    remote.answer = {
      'items': [row('a')],
      'totals': shared,
    };
    await open('me');
    for (var i = 0; i < 21; i++) {
      await open('f$i');
    }
    expect(await repo.stored('f0'), isNull);
    expect(await repo.stored('f1'), isNotNull);
    expect(await repo.stored('f20'), isNotNull);
    expect(await repo.stored('me'), isNotNull);
  });

  test('a block drops them all, also the answer on its way', () async {
    remote.answer = {
      'items': [row('a')],
      'totals': shared,
    };
    await open('leo');
    remote.meanwhile = () => repo.forgetStored();
    await open('ana');
    expect(await repo.stored('leo'), isNull);
    expect(await repo.stored('ana'), isNull);
  });

  test('my reaction reaches the stored copy and the Muro', () async {
    remote.answer = {
      'items': [row('a')],
      'totals': shared,
    };
    await open('ana');
    const target = ActivityTarget('a');
    await repo.react('ana', target, ReactionKind.cheer);
    final item = (await repo.stored('ana'))!.activity.items.single;
    expect(item.reactions.mine, ReactionKind.cheer);
    verify(() => feed.react(target, ReactionKind.cheer)).called(1);
  });

  test('a reaction still to be sent shows on what arrives', () async {
    await outbox.put('me', targetKey(const ActivityTarget('a')), 'love');
    remote.answer = {
      'items': [row('a')],
      'totals': shared,
    };
    final item = (await open('ana'))!.activity.items.single;
    expect(item.reactions.mine, ReactionKind.love);
  });

  test('photos come in pages; null when there is no profile', () async {
    remote.photoRows = [
      for (var i = 0; i < PersonRepository.photosPage; i++) row('p$i', photo),
    ];
    final first = (await repo.photos('ana')).getOrElse(() => null)!;
    expect(first.items, hasLength(PersonRepository.photosPage));
    expect(first.next!.id, 'p29');
    remote.photoRows = null;
    expect(await repo.photos('ana'), const Right<Failure, FeedPage?>(null));
  });
}
