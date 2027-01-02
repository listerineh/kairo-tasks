import 'package:flutter/cupertino.dart';

import '../../../../app/theme/app_spacing.dart';
import '../../../../core/extensions/context_extensions.dart';
import '../../../../core/widgets/pressable.dart';
import '../../../photos/domain/entities/task_photo.dart';
import '../../../photos/presentation/widgets/photo_viewer.dart';
import '../../../photos/presentation/widgets/task_photo_image.dart';
import '../../../photos/presentation/widgets/task_photo_thumb.dart';

/// Someone's photo, filling its space; a tap opens it in full.
class FeedPhoto extends StatelessWidget {
  const FeedPhoto({
    required this.photo,
    required this.title,
    this.thumb = true,
    this.radius = AppSpacing.radiusLarge,
    super.key,
  });

  final TaskPhoto photo;

  /// Of its task.
  final String title;
  final bool thumb;
  final double radius;

  @override
  Widget build(BuildContext context) {
    final shown = shownPhoto(context, photo);
    return Semantics(
      container: true,
      button: true,
      image: true,
      label: context.l10n.photoOf(title),
      excludeSemantics: true,
      child: Pressable(
        onPressed: () => showPhotoViewer(context, shown, title),
        pressedScale: 0.98,
        child: ClipRRect(
          borderRadius: BorderRadius.circular(radius),
          child: TaskPhotoImage(photo: shown, thumb: thumb),
        ),
      ),
    );
  }
}

/// [photo], or this phone's own copy of it when it is mine.
TaskPhoto shownPhoto(BuildContext context, TaskPhoto photo) {
  final own = maybePhotosCubit(context)?.state.photoFor(photo.taskId);
  return own != null && own.path == photo.path ? own : photo;
}
