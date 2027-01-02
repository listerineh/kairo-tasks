import 'package:flutter/cupertino.dart';

import '../../../../core/extensions/context_extensions.dart';

/// Asks once before something in a group that is not easy to undo.
Future<bool> confirmGroup(
  BuildContext context, {
  required String title,
  required String body,
  required String action,
  bool destructive = true,
}) async =>
    await showCupertinoDialog<bool>(
      context: context,
      builder: (context) => CupertinoAlertDialog(
        title: Text(title),
        content: Text(body),
        actions: [
          CupertinoDialogAction(
            onPressed: () => Navigator.of(context).pop(false),
            child: Text(context.l10n.cancel),
          ),
          CupertinoDialogAction(
            isDestructiveAction: destructive,
            onPressed: () => Navigator.of(context).pop(true),
            child: Text(action),
          ),
        ],
      ),
    ) ??
    false;
