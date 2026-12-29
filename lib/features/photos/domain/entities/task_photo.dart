import 'package:equatable/equatable.dart';

/// The photo a task was completed with (docs/specs/groups-goals/
/// SPEC-task-photos.md). One per task. [path] and [thumbPath] are its files
/// in the private `task-photos` bucket; [localPath] and [localThumbPath]
/// are copies on this device, when there are any.
class TaskPhoto extends Equatable {
  const TaskPhoto({
    required this.id,
    required this.taskId,
    required this.ownerId,
    required this.path,
    required this.thumbPath,
    required this.width,
    required this.height,
    required this.takenAt,
    this.localPath,
    this.localThumbPath,
  });

  final String id;
  final String taskId;
  final String ownerId;
  final String path;
  final String thumbPath;
  final int width;
  final int height;
  final DateTime takenAt;
  final String? localPath;
  final String? localThumbPath;

  double get aspectRatio => width / height;

  @override
  List<Object?> get props => [
    id,
    taskId,
    ownerId,
    path,
    thumbPath,
    width,
    height,
    takenAt,
    localPath,
    localThumbPath,
  ];
}

/// A photo ready to keep: resized, re-encoded as JPEG without metadata.
class ProcessedPhoto extends Equatable {
  const ProcessedPhoto({
    required this.full,
    required this.thumb,
    required this.width,
    required this.height,
  });

  final List<int> full;
  final List<int> thumb;
  final int width;
  final int height;

  @override
  List<Object?> get props => [full.length, thumb.length, width, height];
}
