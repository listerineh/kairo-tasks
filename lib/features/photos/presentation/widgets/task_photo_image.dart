import 'dart:io';

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../app/theme/app_motion.dart';
import '../../../../core/extensions/context_extensions.dart';
import '../../domain/entities/task_photo.dart';
import '../../domain/repositories/photo_repository.dart';
import '../cubit/photos_cubit.dart';

/// A task photo from wherever it can be read: this device's copy first,
/// otherwise a signed URL (cached by path, so a new URL does not refetch).
/// While loading, or when unreachable, a quiet fill with a photo glyph.
class TaskPhotoImage extends StatefulWidget {
  const TaskPhotoImage({
    required this.photo,
    this.thumb = true,
    this.fit = BoxFit.cover,
    super.key,
  });

  final TaskPhoto photo;
  final bool thumb;
  final BoxFit fit;

  @override
  State<TaskPhotoImage> createState() => _TaskPhotoImageState();
}

class _TaskPhotoImageState extends State<TaskPhotoImage> {
  late Future<PhotoSource?> _source;

  @override
  void initState() {
    super.initState();
    _source = _resolve();
  }

  @override
  void didUpdateWidget(TaskPhotoImage old) {
    super.didUpdateWidget(old);
    if (old.photo != widget.photo || old.thumb != widget.thumb) {
      _source = _resolve();
    }
  }

  Future<PhotoSource?> _resolve() =>
      context.read<PhotosCubit>().source(widget.photo, thumb: widget.thumb);

  @override
  Widget build(BuildContext context) {
    final placeholder = _Placeholder(small: widget.thumb);
    return FutureBuilder<PhotoSource?>(
      future: _source,
      builder: (context, snapshot) => switch (snapshot.data) {
        LocalPhotoSource(:final path) => Image.file(
          File(path),
          fit: widget.fit,
          gaplessPlayback: true,
          errorBuilder: (_, _, _) => placeholder,
        ),
        RemotePhotoSource(:final url, :final cacheKey) => CachedNetworkImage(
          imageUrl: url,
          cacheKey: cacheKey,
          fit: widget.fit,
          fadeInDuration: context.motion.reduced
              ? Duration.zero
              : const Duration(milliseconds: 180),
          placeholder: (_, _) => placeholder,
          errorWidget: (_, _, _) => placeholder,
        ),
        null => placeholder,
      },
    );
  }
}

class _Placeholder extends StatelessWidget {
  const _Placeholder({required this.small});
  final bool small;

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    return ColoredBox(
      color: colors.fill,
      child: Center(
        child: Icon(
          CupertinoIcons.photo,
          size: small ? 14 : 32,
          color: colors.labelSecondary,
        ),
      ),
    );
  }
}
