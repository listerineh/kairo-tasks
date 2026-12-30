import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/extensions/context_extensions.dart';
import '../../domain/entities/task_photo.dart';
import '../cubit/photos_cubit.dart';
import 'task_photo_image.dart';

/// The cubit when the app provides one. Rows also render in places (tests,
/// the gallery) that have no photos, and they simply show none there.
PhotosCubit? maybePhotosCubit(BuildContext context) {
  try {
    return BlocProvider.of<PhotosCubit>(context);
  } on Object {
    return null;
  }
}

/// [taskId]'s photo as a 28 pt rounded thumbnail at the end of a row, or
/// nothing when the task has no photo.
class TaskPhotoThumb extends StatelessWidget {
  const TaskPhotoThumb({required this.taskId, required this.title, super.key});

  final String taskId;
  final String title;

  static const double size = 28;

  @override
  Widget build(BuildContext context) {
    final cubit = maybePhotosCubit(context);
    if (cubit == null) return const SizedBox.shrink();
    return BlocSelector<PhotosCubit, PhotosState, TaskPhoto?>(
      bloc: cubit,
      selector: (state) => state.photoFor(taskId),
      builder: (context, photo) {
        if (photo == null) return const SizedBox.shrink();
        return Padding(
          padding: const EdgeInsetsDirectional.only(start: 8),
          child: Semantics(
            image: true,
            label: context.l10n.photoOf(title),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(8),
              child: SizedBox.square(
                dimension: size,
                child: TaskPhotoImage(photo: photo),
              ),
            ),
          ),
        );
      },
    );
  }
}
