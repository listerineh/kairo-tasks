import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:kairotasks/core/database/app_database.dart';
import 'package:kairotasks/core/errors/exceptions.dart';
import 'package:kairotasks/core/network/network_info.dart';
import 'package:kairotasks/features/photos/data/datasources/photo_files.dart';
import 'package:kairotasks/features/photos/data/datasources/photo_local_store.dart';
import 'package:kairotasks/features/photos/data/datasources/photo_remote_datasource.dart';
import 'package:kairotasks/features/photos/data/repositories/photo_repository_impl.dart';
import 'package:kairotasks/features/photos/domain/entities/task_photo.dart';
import 'package:kairotasks/features/photos/domain/repositories/photo_repository.dart';
import 'package:mocktail/mocktail.dart';

import '../../../helpers/mocks.dart';
import '../../../helpers/test_database.dart';

class MockPhotoRemote extends Mock implements PhotoRemoteDataSource {}

class FakeNetwork implements NetworkInfo {
  final changes = StreamController<bool>.broadcast();

  @override
  Future<bool> get isConnected async => true;

  @override
  Stream<bool> get onConnectionChanged => changes.stream;
}

/// Files in memory.
class MemoryPhotoFiles implements PhotoFiles {
  final files = <String, List<int>>{};
  final seenBefore = <String, String>{};

  @override
  Future<String?> seen(String key) async => seenBefore[key];

  @override
  Future<String> write(String name, List<int> bytes) async {
    final path = '/photos/$name.jpg';
    files[path] = bytes;
    return path;
  }

  @override
  Future<List<int>?> read(String path) async => files[path];

  @override
  Future<bool> exists(String path) async => files.containsKey(path);

  @override
  Future<void> delete(String? path) async => files.remove(path);
}

void main() {
  late MockPhotoRemote remote;
  late AppDatabase db;
  late DriftPhotoLocalStore store;
  late MemoryPhotoFiles files;
  late FakeNetwork network;
  late PhotoRepositoryImpl repository;
  final now = DateTime.utc(2026, 12, 29, 9);
  const offline = NetworkException(message: 'offline');
  const photo = ProcessedPhoto(
    full: [1, 2, 3],
    thumb: [4],
    width: 1280,
    height: 960,
  );

  final someonesPhoto = TaskPhoto(
    id: 'a',
    taskId: 'a',
    ownerId: 'friend',
    path: 'a.jpg',
    thumbPath: 'a_thumb.jpg',
    width: 10,
    height: 10,
    takenAt: now,
  );

  Map<String, dynamic> serverRow(String taskId, {String owner = 'me'}) => {
    'id': 'p-$taskId',
    'task_id': taskId,
    'owner_id': owner,
    'path': '$owner/$taskId/p-$taskId.jpg',
    'thumb_path': '$owner/$taskId/p-${taskId}_thumb.jpg',
    'width': 1280,
    'height': 960,
    'taken_at': '2026-12-28T10:00:00.000Z',
  };

  setUpAll(() => registerFallbackValue(<String, dynamic>{}));

  setUp(() {
    remote = MockPhotoRemote();
    db = testDatabase();
    store = DriftPhotoLocalStore(db);
    files = MemoryPhotoFiles();
    network = FakeNetwork();
    var ids = 0;
    repository = PhotoRepositoryImpl(
      remote,
      store,
      files,
      network,
      FakeCurrentUser(),
      clock: () => now,
      newId: () => 'local-${++ids}',
      retryAfter: const Duration(hours: 1),
    );
    when(() => remote.changes()).thenAnswer((_) => const Stream.empty());
    when(() => remote.fetchPhotos()).thenAnswer((_) async => []);
    when(() => remote.uploadFile(any(), any())).thenAnswer((_) async {});
    when(() => remote.upsertPhoto(any())).thenAnswer((_) async {});
    when(() => remote.deletePhoto(any())).thenAnswer((_) async {});
    when(() => remote.removeFiles(any())).thenAnswer((_) async {});
    when(() => remote.signedUrl(any(), expiresIn: any(named: 'expiresIn')))
        .thenAnswer((i) async => 'https://signed/${i.positionalArguments[0]}');
  });

  tearDown(() async {
    unawaited(network.changes.close());
    await db.close();
  });

  Future<Map<String, TaskPhoto>> latest() async {
    Map<String, TaskPhoto>? last;
    final sub = repository.watchPhotos().listen((p) => last = p);
    await pumpEventQueue();
    await sub.cancel();
    return last ?? const {};
  }

  test('attach keeps the files on the device and uploads files, then the '
      'row without local fields', () async {
    final result = await repository.attach('t1', photo);
    await pumpEventQueue();

    final kept = result.getOrElse(() => throw StateError('failed'));
    expect(kept.path, 'me/t1/local-1.jpg');
    expect(kept.thumbPath, 'me/t1/local-1_thumb.jpg');
    expect(files.files[kept.localPath], [1, 2, 3]);
    expect(files.files[kept.localThumbPath], [4]);

    final calls = verifyInOrder([
      () => remote.uploadFile('me/t1/local-1.jpg', [1, 2, 3]),
      () => remote.uploadFile('me/t1/local-1_thumb.jpg', [4]),
      () => remote.upsertPhoto(captureAny()),
    ]);
    final row = calls[2].captured.single as Map<String, dynamic>;
    expect(row.keys.where((k) => k.startsWith('_')), isEmpty);
    expect(row['owner_id'], 'me');
    expect(await store.readOutbox('me'), isEmpty);
  });

  test('offline: the photo shows at once and waits in the outbox', () async {
    when(() => remote.uploadFile(any(), any())).thenThrow(offline);
    when(() => remote.fetchPhotos()).thenThrow(offline);

    await repository.attach('t1', photo);
    final photos = await latest();

    expect(photos['t1']?.localPath, '/photos/local-1.jpg');
    expect(await store.readOutbox('me'), hasLength(1));
    verifyNever(() => remote.upsertPhoto(any()));
  });

  test(
    'a task not on the server yet (23503) keeps the upload queued',
    () async {
      when(() => remote.upsertPhoto(any()))
          .thenThrow(const ServerException(message: 'fk', code: '23503'));

      await repository.attach('t1', photo);
      await pumpEventQueue();

      expect(await store.readOutbox('me'), hasLength(1));
    },
  );

  test('a task of someone else (KP001) drops the upload', () async {
    when(() => remote.upsertPhoto(any()))
        .thenThrow(const ServerException(message: 'not yours', code: 'KP001'));

    await repository.attach('t1', photo);
    await pumpEventQueue();

    expect(await store.readOutbox('me'), isEmpty);
  });

  test('retaking replaces the earlier photo and removes its files', () async {
    await repository.attach('t1', photo);
    await pumpEventQueue();
    await repository.attach('t1', photo);
    await pumpEventQueue();

    expect(files.files.keys, [
      '/photos/local-2.jpg',
      '/photos/local-2_thumb.jpg',
    ]);
    verify(
      () =>
          remote.removeFiles(['me/t1/local-1.jpg', 'me/t1/local-1_thumb.jpg']),
    ).called(1);
  });

  test(
    'remove deletes the row, the bucket files and the local copies',
    () async {
      await repository.attach('t1', photo);
      await pumpEventQueue();

      await repository.remove('t1');
      await pumpEventQueue();

      verify(() => remote.deletePhoto('t1')).called(1);
      verify(
        () => remote.removeFiles([
          'me/t1/local-1.jpg',
          'me/t1/local-1_thumb.jpg',
        ]),
      ).called(1);
      expect(files.files, isEmpty);
      expect(await latest(), isNot(contains('t1')));
    },
  );

  test(
    "a friend's photo comes from the server and reads by signed URL",
    () async {
      when(() => remote.fetchPhotos())
          .thenAnswer((_) async => [serverRow('shared', owner: 'friend')]);

      final photos = await latest();
      final shared = photos['shared']!;
      expect(shared.ownerId, 'friend');
      expect(shared.localPath, isNull);

      final source = await repository.source(shared, thumb: true);
      expect(source, isA<RemotePhotoSource>());
      final remoteSource = source! as RemotePhotoSource;
      expect(
        remoteSource.url,
        'https://signed/friend/shared/p-shared_thumb.jpg',
      );
      expect(remoteSource.cacheKey, 'friend/shared/p-shared_thumb.jpg');

      // The signed URL is reused, not requested again.
      await repository.source(shared, thumb: true);
      verify(() => remote.signedUrl(any(), expiresIn: any(named: 'expiresIn')))
          .called(1);
    },
  );

  test('the links of a page are asked for once, together', () async {
    when(() => remote.signedUrls(any(), expiresIn: any(named: 'expiresIn')))
        .thenAnswer(
          (i) async => {
            for (final p in i.positionalArguments[0] as List<String>)
              p: 'https://signed/$p',
          },
        );
    await repository.prepareSources(['a.jpg', 'b.jpg', 'a.jpg']);
    await repository.prepareSources(['a.jpg']);
    await repository.prepareSources([]);
    final asked = verify(
      () => remote.signedUrls(captureAny(), expiresIn: any(named: 'expiresIn')),
    ).captured;
    expect(asked, [
      ['a.jpg', 'b.jpg'],
    ]);
    final source = await repository.source(someonesPhoto, thumb: false);
    expect((source! as RemotePhotoSource).url, 'https://signed/a.jpg');
    verifyNever(
      () => remote.signedUrl(any(), expiresIn: any(named: 'expiresIn')),
    );
  });

  test('offline, a photo already seen still shows', () async {
    when(() => remote.signedUrl(any(), expiresIn: any(named: 'expiresIn')))
        .thenThrow(offline);
    expect(await repository.source(someonesPhoto, thumb: false), isNull);

    files.seenBefore['a.jpg'] = '/cache/a.jpg';
    final source = await repository.source(someonesPhoto, thumb: false);
    expect((source! as LocalPhotoSource).path, '/cache/a.jpg');
  });

  test('my own photo reads from the device copy', () async {
    final kept = (await repository.attach(
      't1',
      photo,
    )).getOrElse(() => throw StateError('failed'));
    final source = await repository.source(kept, thumb: false);
    expect(source, isA<LocalPhotoSource>());
    expect((source! as LocalPhotoSource).path, '/photos/local-1.jpg');
  });

  test('refresh keeps the local paths of rows the server confirms', () async {
    await repository.attach('t1', photo);
    await pumpEventQueue();
    when(() => remote.fetchPhotos()).thenAnswer(
      (_) async => [
        {
          ...serverRow('t1'),
          'id': 'local-1',
          'path': 'me/t1/local-1.jpg',
          'thumb_path': 'me/t1/local-1_thumb.jpg',
        },
      ],
    );

    final photos = await latest();
    expect(photos['t1']?.localPath, '/photos/local-1.jpg');
  });

  test(
    'forgetLocal deletes the files, rows and outbox of that account only',
    () async {
      // One photo uploaded, one waiting offline.
      await repository.attach('t1', photo);
      when(() => remote.uploadFile(any(), any())).thenThrow(offline);
      await repository.attach('t2', photo);
      await store.putRow('other', serverRow('t9', owner: 'other'));
      expect(files.files, hasLength(4));

      await repository.forgetLocal('me');

      expect(files.files, isEmpty);
      expect(await store.readRows('me'), isEmpty);
      expect(await store.readOutbox('me'), isEmpty);
      expect(await store.readRows('other'), hasLength(1));
    },
  );
}
