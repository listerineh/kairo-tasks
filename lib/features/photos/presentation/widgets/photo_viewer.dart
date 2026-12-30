import 'dart:async';

import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../app/theme/app_motion.dart';
import '../../../../core/extensions/context_extensions.dart';
import '../../domain/entities/task_photo.dart';
import '../cubit/photos_cubit.dart';
import 'task_photo_image.dart';

/// Full-screen photo on black, with pinch zoom and a close button.
void showPhotoViewer(BuildContext context, TaskPhoto photo, String title) {
  final cubit = context.read<PhotosCubit>();
  unawaited(
    Navigator.of(context, rootNavigator: true).push(
      PageRouteBuilder<void>(
        opaque: false,
        barrierColor: Colors.black,
        transitionDuration: context.motion.reduced
            ? Duration.zero
            : const Duration(milliseconds: 220),
        pageBuilder: (_, _, _) => BlocProvider.value(
          value: cubit,
          child: PhotoViewer(photo: photo, title: title),
        ),
        transitionsBuilder: (_, animation, _, child) =>
            FadeTransition(opacity: animation, child: child),
      ),
    ),
  );
}

class PhotoViewer extends StatelessWidget {
  const PhotoViewer({required this.photo, required this.title, super.key});

  final TaskPhoto photo;
  final String title;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return Scaffold(
      backgroundColor: Colors.black,
      body: Stack(
        children: [
          Positioned.fill(
            child: InteractiveViewer(
              maxScale: 4,
              child: Center(
                child: Semantics(
                  image: true,
                  label: l10n.photoOf(title),
                  child: AspectRatio(
                    aspectRatio: photo.aspectRatio,
                    child: TaskPhotoImage(
                      photo: photo,
                      thumb: false,
                      fit: BoxFit.contain,
                    ),
                  ),
                ),
              ),
            ),
          ),
          SafeArea(
            child: Align(
              alignment: Alignment.topRight,
              child: Padding(
                padding: const EdgeInsets.all(8),
                child: IconButton(
                  tooltip: l10n.close,
                  onPressed: () => Navigator.of(context).pop(),
                  style: IconButton.styleFrom(
                    backgroundColor: Colors.white.withValues(alpha: 0.16),
                    minimumSize: const Size(44, 44),
                  ),
                  icon: const Icon(CupertinoIcons.xmark, color: Colors.white),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
