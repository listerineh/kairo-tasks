import 'package:dartz/dartz.dart';

import '../../../../core/errors/failures.dart';
import '../entities/task_photo.dart';

/// Where a photo can be shown from.
sealed class PhotoSource {
  const PhotoSource();
}

class LocalPhotoSource extends PhotoSource {
  const LocalPhotoSource(this.path);
  final String path;
}

class RemotePhotoSource extends PhotoSource {
  const RemotePhotoSource(this.url, {required this.cacheKey});
  final String url;

  /// Stable across signed URLs, so the image cache does not refetch.
  final String cacheKey;
}

/// Task photos, offline first: a photo is kept on the device at once and
/// uploaded when its task is on the server.
abstract class PhotoRepository {
  /// Every photo I can see (mine and those of tasks shared with me), by
  /// task id.
  Stream<Map<String, TaskPhoto>> watchPhotos();

  /// Keeps [photo] as [taskId]'s photo, replacing any earlier one.
  Future<Either<Failure, TaskPhoto>> attach(
    String taskId,
    ProcessedPhoto photo,
  );

  /// Removes [taskId]'s photo, here and on the server.
  Future<Either<Failure, Unit>> remove(String taskId);

  /// Deletes everything of [userId] kept on this device: the photo files,
  /// the stored rows and the outbox. Nothing is sent to the server (account
  /// deletion removes it there).
  Future<void> forgetLocal(String userId);

  /// The file to show: the local copy when there is one, otherwise a
  /// signed URL. Null when it cannot be reached (offline, no copy).
  Future<PhotoSource?> source(TaskPhoto photo, {required bool thumb});
}
