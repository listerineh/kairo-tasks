import 'dart:typed_data';

import 'package:injectable/injectable.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../../core/network/guard_remote.dart';

/// Raw Supabase access for `task_photos` and the private `task-photos`
/// bucket. Throws `ServerException` on a server error and
/// `NetworkException` when offline.
abstract class PhotoRemoteDataSource {
  /// Every photo row RLS lets me see: mine and those of tasks shared with
  /// me.
  Future<List<Map<String, dynamic>>> fetchPhotos();

  Future<void> uploadFile(String path, List<int> bytes);

  Future<void> removeFiles(List<String> paths);

  /// Inserts the row, replacing the task's earlier photo row if any.
  Future<void> upsertPhoto(Map<String, dynamic> row);

  Future<void> deletePhoto(String taskId);

  /// A URL valid for [expiresIn] seconds.
  Future<String> signedUrl(String path, {int expiresIn = 3600});

  /// The same for many files at once, by path. A file that cannot be signed
  /// is left out.
  Future<Map<String, String>> signedUrls(
    List<String> paths, {
    int expiresIn = 3600,
  });

  /// Fires whenever a photo I can see changes remotely.
  Stream<void> changes();
}

@LazySingleton(as: PhotoRemoteDataSource)
class PhotoRemoteDataSourceImpl implements PhotoRemoteDataSource {
  PhotoRemoteDataSourceImpl(this._client);

  final SupabaseClient _client;

  static const bucket = 'task-photos';

  StorageFileApi get _files => _client.storage.from(bucket);

  @override
  Future<List<Map<String, dynamic>>> fetchPhotos() => guardRemote(() async {
    final rows = await _client.from('task_photos').select();
    return List<Map<String, dynamic>>.from(rows);
  });

  @override
  Future<void> uploadFile(String path, List<int> bytes) => guardRemote(
    () => _files.uploadBinary(
      path,
      Uint8List.fromList(bytes),
      fileOptions: const FileOptions(contentType: 'image/jpeg', upsert: true),
    ),
  );

  @override
  Future<void> removeFiles(List<String> paths) =>
      guardRemote(() => _files.remove(paths));

  @override
  Future<void> upsertPhoto(Map<String, dynamic> row) => guardRemote(
    () => _client.from('task_photos').upsert(row, onConflict: 'task_id'),
  );

  @override
  Future<void> deletePhoto(String taskId) => guardRemote(
    () => _client.from('task_photos').delete().eq('task_id', taskId),
  );

  @override
  Future<String> signedUrl(String path, {int expiresIn = 3600}) =>
      guardRemote(() => _files.createSignedUrl(path, expiresIn));

  @override
  Future<Map<String, String>> signedUrls(
    List<String> paths, {
    int expiresIn = 3600,
  }) => guardRemote(() async {
    final results = await _files.createSignedUrlsResult(paths, expiresIn);
    return {
      for (final r in results)
        if (r is SignedUrlSuccess) r.path: r.signedUrl,
    };
  });

  @override
  Stream<void> changes() =>
      _client.from('task_photos').stream(primaryKey: ['id']).map((_) {});
}
