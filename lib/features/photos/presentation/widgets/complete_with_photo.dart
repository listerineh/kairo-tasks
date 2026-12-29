import 'dart:async';

import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../../core/extensions/context_extensions.dart';
import '../cubit/photos_cubit.dart';

/// Opens the camera for [taskId] and, once a photo is kept, runs
/// [onSaved] (completing the task). Cancelling changes nothing; a refused
/// camera explains itself and offers the system settings.
Future<PhotoCaptureResult> takeTaskPhoto(
  BuildContext context,
  String taskId, {
  VoidCallback? onSaved,
}) async {
  final cubit = context.read<PhotosCubit>();
  final messenger = ScaffoldMessenger.maybeOf(context);
  final l10n = context.l10n;
  final result = await cubit.capture(taskId);
  switch (result) {
    case PhotoCaptureResult.saved:
      onSaved?.call();
    case PhotoCaptureResult.cancelled:
      break;
    case PhotoCaptureResult.denied:
      if (context.mounted) await _explainDenied(context);
    case PhotoCaptureResult.failed:
      messenger
        ?..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            content: Text(l10n.photoFailed),
            behavior: SnackBarBehavior.floating,
          ),
        );
  }
  return result;
}

Future<void> _explainDenied(BuildContext context) {
  final l10n = context.l10n;
  return showCupertinoDialog<void>(
    context: context,
    builder: (dialog) => CupertinoAlertDialog(
      title: Text(l10n.photoCameraDeniedTitle),
      content: Text(l10n.photoCameraDeniedBody),
      actions: [
        CupertinoDialogAction(
          onPressed: () => Navigator.of(dialog).pop(),
          child: Text(l10n.cancel),
        ),
        CupertinoDialogAction(
          isDefaultAction: true,
          onPressed: () {
            Navigator.of(dialog).pop();
            unawaited(launchUrl(Uri.parse('app-settings:')));
          },
          child: Text(l10n.photoOpenSettings),
        ),
      ],
    ),
  );
}

/// Asks before removing [taskId]'s photo.
Future<void> confirmRemovePhoto(BuildContext context, String taskId) async {
  final l10n = context.l10n;
  final cubit = context.read<PhotosCubit>();
  final ok = await showCupertinoDialog<bool>(
    context: context,
    builder: (dialog) => CupertinoAlertDialog(
      title: Text(l10n.photoRemoveTitle),
      content: Text(l10n.photoRemoveBody),
      actions: [
        CupertinoDialogAction(
          onPressed: () => Navigator.of(dialog).pop(false),
          child: Text(l10n.cancel),
        ),
        CupertinoDialogAction(
          isDestructiveAction: true,
          onPressed: () => Navigator.of(dialog).pop(true),
          child: Text(l10n.photoRemove),
        ),
      ],
    ),
  );
  if (ok ?? false) await cubit.remove(taskId);
}
