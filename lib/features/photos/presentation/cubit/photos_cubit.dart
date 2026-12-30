import 'dart:async';

import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:injectable/injectable.dart';

import '../../../../core/services/logger_service.dart';
import '../../domain/entities/task_photo.dart';
import '../../domain/repositories/photo_repository.dart';
import '../../domain/services/photo_processor.dart';

/// What happened when the camera was opened for a task.
enum PhotoCaptureResult { saved, cancelled, denied, failed }

class PhotosState extends Equatable {
  const PhotosState({this.photos = const {}, this.busyTaskId});

  /// Every photo I can see, by task id.
  final Map<String, TaskPhoto> photos;

  /// The task whose photo is being processed, if any.
  final String? busyTaskId;

  TaskPhoto? photoFor(String taskId) => photos[taskId];

  PhotosState copyWith({
    Map<String, TaskPhoto>? photos,
    String? Function()? busyTaskId,
  }) => PhotosState(
    photos: photos ?? this.photos,
    busyTaskId: busyTaskId == null ? this.busyTaskId : busyTaskId(),
  );

  @override
  List<Object?> get props => [photos, busyTaskId];
}

/// Task photos for the whole app: watches them, and runs the camera →
/// process → keep flow. Completing the task is left to the caller, so this
/// cubit does not depend on the tasks feature.
@injectable
class PhotosCubit extends Cubit<PhotosState> {
  PhotosCubit(this._repository, this._capture, this._processor)
    : super(const PhotosState());

  final PhotoRepository _repository;
  final PhotoCapture _capture;
  final PhotoProcessor _processor;
  StreamSubscription<Map<String, TaskPhoto>>? _subscription;

  void load() {
    unawaited(_subscription?.cancel());
    _subscription = _repository.watchPhotos().listen(
      (photos) => emit(state.copyWith(photos: photos)),
      onError: (Object e) => LoggerService.instance.warning(
        'Photos unavailable',
        data: {'error': '$e'},
      ),
    );
  }

  /// Opens the camera and keeps the photo as [taskId]'s.
  Future<PhotoCaptureResult> capture(String taskId) async {
    final String? path;
    try {
      path = await _capture.takePhoto();
    } on CameraDenied {
      return PhotoCaptureResult.denied;
    } on Object catch (e) {
      _log('photos.camera', e);
      return PhotoCaptureResult.failed;
    }
    if (path == null) return PhotoCaptureResult.cancelled;

    emit(state.copyWith(busyTaskId: () => taskId));
    try {
      final processed = await _processor.process(path);
      final result = await _repository.attach(taskId, processed);
      final outcome = result.fold((failure) {
        _log('photos.attach', failure.message);
        return PhotoCaptureResult.failed;
      }, (photo) {
        // Shown at once, before the repository stream catches up.
        emit(state.copyWith(photos: {...state.photos, taskId: photo}));
        return PhotoCaptureResult.saved;
      });
      return outcome;
    } on Object catch (e) {
      _log('photos.process', e);
      return PhotoCaptureResult.failed;
    } finally {
      emit(state.copyWith(busyTaskId: () => null));
    }
  }

  Future<void> remove(String taskId) async {
    if (!state.photos.containsKey(taskId)) return;
    emit(state.copyWith(photos: {...state.photos}..remove(taskId)));
    final result = await _repository.remove(taskId);
    result.fold((failure) => _log('photos.remove', failure.message), (_) {});
  }

  Future<PhotoSource?> source(TaskPhoto photo, {required bool thumb}) =>
      _repository.source(photo, thumb: thumb);

  static void _log(String operation, Object detail) => LoggerService
      .instance
      .warning('Photo', data: {'operation': operation, 'detail': '$detail'});

  @override
  Future<void> close() async {
    await _subscription?.cancel();
    return super.close();
  }
}
