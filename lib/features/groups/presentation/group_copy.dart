import 'package:flutter/widgets.dart';

import '../../../core/errors/failures.dart';
import '../../../core/extensions/context_extensions.dart';
import '../../../generated/app_localizations.dart';
import '../../safety/presentation/widgets/safety_notice.dart';
import '../domain/entities/group.dart';
import '../domain/group_failures.dart';

/// What to say when something in a group could not be done.
String groupFailureText(AppLocalizations l10n, Failure failure) =>
    switch (failure) {
      GroupFullFailure() => l10n.groupFull,
      TooManyGroupsFailure() => l10n.groupTooMany,
      GroupLinkFailure() => l10n.groupLinkBad,
      NetworkFailure() => l10n.needsConnection,
      _ => l10n.socialActionFailed,
    };

String? groupRoleLabel(AppLocalizations l10n, GroupRole role) => switch (role) {
  GroupRole.owner => l10n.groupRoleOwner,
  GroupRole.admin => l10n.groupRoleAdmin,
  GroupRole.member => null,
};

/// Waits for [action] and says how it went: [done] when it worked, if there
/// is something to say. True when it worked. [stays]: see [SafetyNotice.show].
Future<bool> runGroupAction(
  BuildContext context,
  Future<Failure?> Function() action, {
  String? done,
  bool stays = false,
}) async {
  final l10n = context.l10n;
  final notice = SafetyNotice.of(context);
  final failure = await action();
  if (failure != null) {
    notice.show(groupFailureText(l10n, failure), stays: true);
  } else if (done != null) {
    notice.show(done, stays: stays);
  }
  return failure == null;
}
