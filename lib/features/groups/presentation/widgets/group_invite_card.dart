import 'dart:async';

import 'package:flutter/cupertino.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../app/theme/app_spacing.dart';
import '../../../../core/extensions/context_extensions.dart';
import '../../../../core/widgets/kairo_card.dart';
import '../../../../core/widgets/online_builder.dart';
import '../../../social/presentation/widgets/request_card.dart';
import '../../domain/entities/group.dart';
import '../cubit/groups_cubit.dart';
import '../group_copy.dart';
import 'group_avatar.dart';

/// An invitation to a group, on `ink` as a friend request.
class GroupInviteCard extends StatelessWidget {
  const GroupInviteCard({
    required this.invite,
    required this.onJoined,
    super.key,
  });

  final GroupInvite invite;

  /// With the id of the group, once in it.
  final ValueChanged<String> onJoined;

  Future<void> _answer(BuildContext context, {required bool accept}) async {
    final cubit = context.read<GroupsCubit>();
    if (accept) unawaited(HapticFeedback.lightImpact());
    final worked = await runGroupAction(
      context,
      () => cubit.answer(invite, accept: accept),
    );
    if (worked && accept) onJoined(invite.id);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final colors = context.appColors;
    final type = context.typography;
    final who = Row(
      children: [
        GroupAvatar(name: invite.name, tone: invite.tone),
        const SizedBox(width: AppSpacing.spacing12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                l10n.groupInviteFrom(invite.invitedBy, invite.name),
                style: type.headline.copyWith(color: colors.onInk),
              ),
              Text(
                l10n.groupPeople(invite.people),
                style: type.footnote.copyWith(color: colors.onInkSecondary),
              ),
            ],
          ),
        ),
      ],
    );
    final large = MediaQuery.textScalerOf(context).scale(1) > 1.3;
    return BlocSelector<GroupsCubit, GroupsState, bool>(
      selector: (state) => state.answering.contains(invite.id),
      builder: (context, busy) => OnlineBuilder(
        builder: (context, online) {
          final free = online && !busy;
          final actions = Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              RequestButton(
                icon: CupertinoIcons.xmark,
                label: l10n.groupInviteDecline(invite.name),
                background: Color.alphaBlend(
                  colors.onInk.withValues(alpha: 0.1),
                  colors.ink,
                ),
                foreground: colors.onInk,
                onTap: free
                    ? () => unawaited(_answer(context, accept: false))
                    : null,
              ),
              const SizedBox(width: AppSpacing.spacing8),
              RequestButton(
                icon: CupertinoIcons.checkmark_alt,
                label: l10n.groupInviteAccept(invite.name),
                background: colors.lime,
                foreground: colors.onLime,
                onTap: free
                    ? () => unawaited(_answer(context, accept: true))
                    : null,
              ),
            ],
          );
          return KairoCard(
            style: KairoCardStyle.ink,
            padding: const EdgeInsets.fromLTRB(16, 14, 14, 14),
            child: large
                ? Column(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      who,
                      const SizedBox(height: AppSpacing.spacing8),
                      actions,
                    ],
                  )
                : Row(
                    children: [
                      Expanded(child: who),
                      const SizedBox(width: AppSpacing.spacing8),
                      actions,
                    ],
                  ),
          );
        },
      ),
    );
  }
}
