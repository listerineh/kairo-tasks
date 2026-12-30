import '../../domain/entities/task_photo.dart';

/// `task_photos` rows. The cached copy also carries this device's file
/// paths under [localKey] and [localThumbKey]; they never reach the server.
abstract final class TaskPhotoModel {
  static const localKey = '_local';
  static const localThumbKey = '_local_thumb';

  static TaskPhoto fromJson(Map<String, dynamic> json) => TaskPhoto(
    id: json['id'] as String,
    taskId: json['task_id'] as String,
    ownerId: json['owner_id'] as String,
    path: json['path'] as String,
    thumbPath: json['thumb_path'] as String,
    width: (json['width'] as num).toInt(),
    height: (json['height'] as num).toInt(),
    takenAt: DateTime.parse(json['taken_at'] as String).toLocal(),
    localPath: json[localKey] as String?,
    localThumbPath: json[localThumbKey] as String?,
  );

  /// Where a photo's files live in the bucket: `<owner>/<task>/<id>.jpg`.
  static String pathFor(String ownerId, String taskId, String id) =>
      '$ownerId/$taskId/$id.jpg';

  static String thumbPathFor(String ownerId, String taskId, String id) =>
      '$ownerId/$taskId/${id}_thumb.jpg';

  /// The columns the server stores.
  static Map<String, dynamic> serverColumns(Map<String, dynamic> row) => {
    for (final e in row.entries)
      if (!e.key.startsWith('_')) e.key: e.value,
  };
}
