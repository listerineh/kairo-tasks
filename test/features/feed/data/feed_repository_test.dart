import 'package:flutter_test/flutter_test.dart';
import 'package:kairotasks/core/cache/json_cache.dart';
import 'package:kairotasks/core/errors/exceptions.dart';
import 'package:kairotasks/core/errors/failures.dart';
import 'package:kairotasks/features/feed/data/datasources/feed_remote_datasource.dart';
import 'package:kairotasks/features/feed/data/repositories/feed_repository_impl.dart';
import 'package:kairotasks/features/feed/domain/entities/feed_item.dart';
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
    final db = testDatabase();
    addTearDown(db.close);
    remote = _FakeRemote();
    photos = _MockPhotos();
    when(() => photos.prepareSources(any())).thenAnswer((_) async {});
    repo = FeedRepositoryImpl(remote, FakeCurrentUser(), JsonCache(db), photos);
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
}
