import 'dart:async';

import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';

import '../../../../app/di/injection.dart';
import '../../../../app/theme/app_spacing.dart';
import '../../../../core/extensions/context_extensions.dart';
import '../../../../core/widgets/online_builder.dart';
import '../../domain/entities/report.dart';
import '../../domain/repositories/safety_repository.dart';
import 'report_sheet.dart';

/// Asks once and blocks. True when the person is now blocked.
Future<bool> confirmBlock(
  BuildContext context, {
  required String userId,
  required String name,
}) async {
  final l10n = context.l10n;
  final messenger = ScaffoldMessenger.of(context);
  final yes = await showCupertinoDialog<bool>(
    context: context,
    builder: (context) => CupertinoAlertDialog(
      title: Text(l10n.blockQuestion(name)),
      content: Text(l10n.blockHint),
      actions: [
        CupertinoDialogAction(
          onPressed: () => Navigator.of(context).pop(false),
          child: Text(l10n.cancel),
        ),
        CupertinoDialogAction(
          isDestructiveAction: true,
          onPressed: () => Navigator.of(context).pop(true),
          child: Text(l10n.block),
        ),
      ],
    ),
  );
  if (!(yes ?? false)) return false;
  final result = await getIt<SafetyRepository>().block(userId);
  messenger
    ..hideCurrentSnackBar()
    ..showSnackBar(
      SnackBar(
        content: Text(
          result.isRight() ? l10n.blockDone(name) : l10n.socialActionFailed,
        ),
        behavior: SnackBarBehavior.floating,
      ),
    );
  return result.isRight();
}

/// Reports a person. True when they were blocked too.
Future<bool> reportPerson(
  BuildContext context, {
  required String userId,
  required String name,
}) => showReportSheet(
  context,
  ReportTarget(kind: ReportKind.profile, id: userId, personName: name),
);

enum _Choice { report, block }

/// The three dots next to someone who is not a friend: report or block.
class PersonSafetyButton extends StatelessWidget {
  const PersonSafetyButton({
    required this.userId,
    required this.name,
    this.color,
    super.key,
  });

  final String userId;
  final String name;

  /// The dots' color, for a card that is not on the usual ground.
  final Color? color;

  @override
  Widget build(BuildContext context) => OnlineBuilder(
    builder: (context, online) => IconButton(
      tooltip: context.l10n.moreOptionsFor(name),
      constraints: const BoxConstraints(
        minWidth: AppSpacing.minTouchTarget,
        minHeight: AppSpacing.minTouchTarget,
      ),
      onPressed: online ? () => unawaited(_open(context)) : null,
      icon: Icon(
        CupertinoIcons.ellipsis,
        size: 20,
        color: color ?? context.appColors.labelSecondary,
      ),
    ),
  );

  Future<void> _open(BuildContext context) async {
    final l10n = context.l10n;
    final choice = await showCupertinoModalPopup<_Choice>(
      context: context,
      builder: (context) => CupertinoActionSheet(
        title: Text(name),
        actions: [
          CupertinoActionSheetAction(
            onPressed: () => Navigator.of(context).pop(_Choice.report),
            child: Text(l10n.report),
          ),
          CupertinoActionSheetAction(
            isDestructiveAction: true,
            onPressed: () => Navigator.of(context).pop(_Choice.block),
            child: Text(l10n.block),
          ),
        ],
        cancelButton: CupertinoActionSheetAction(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(l10n.cancel),
        ),
      ),
    );
    if (choice == null || !context.mounted) return;
    switch (choice) {
      case _Choice.report:
        await reportPerson(context, userId: userId, name: name);
      case _Choice.block:
        await confirmBlock(context, userId: userId, name: name);
    }
  }
}
