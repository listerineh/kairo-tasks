import 'dart:async';

import 'package:flutter/cupertino.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../app/theme/app_spacing.dart';
import '../../../../core/errors/failures.dart';
import '../../../../core/extensions/context_extensions.dart';
import '../../../../core/widgets/kairo_button.dart';
import '../../../../core/widgets/kairo_sheet.dart';
import '../../../../core/widgets/online_builder.dart';
import '../../../goals/domain/entities/goal.dart';
import '../../../safety/presentation/widgets/person_safety.dart';
import '../../../social/domain/entities/person.dart';
import '../../../social/presentation/bloc/social_bloc.dart';
import '../../../social/presentation/widgets/person_avatar.dart';
import '../../domain/entities/group.dart';
import '../cubit/group_cubit.dart';
import '../group_copy.dart';
import 'confirm_group.dart';
import 'group_avatar.dart';

/// [onProfile] opens the profile, for a friend.
void showGroupMember(
  BuildContext context,
  GroupMember member, {
  required VoidCallback onProfile,
}) {
  final group = context.read<GroupCubit>();
  final social = context.read<SocialBloc>();
  unawaited(
    showKairoSheet<void>(
      context: context,
      builder: (context, controller) => MultiBlocProvider(
        providers: [
          BlocProvider.value(value: group),
          BlocProvider.value(value: social),
        ],
        child: GroupMemberSheet(
          memberId: member.id,
          controller: controller,
          onProfile: onProfile,
        ),
      ),
    ),
  );
}

/// Someone in the group: making friends, what my role lets me do with them,
/// and reporting or blocking.
class GroupMemberSheet extends StatelessWidget {
  const GroupMemberSheet({
    required this.memberId,
    required this.controller,
    required this.onProfile,
    super.key,
  });

  final String memberId;
  final ScrollController controller;
  final VoidCallback onProfile;

  @override
  Widget build(BuildContext context) => BlocBuilder<GroupCubit, GroupState>(
    builder: (context, state) {
      final detail = state.detail;
      final member = detail?.members.where((m) => m.id == memberId).firstOrNull;
      if (detail == null || member == null) return const SizedBox.shrink();
      return OnlineBuilder(
        builder: (context, online) => ListView(
          controller: controller,
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.screenMargin,
            AppSpacing.spacing16,
            AppSpacing.screenMargin,
            AppSpacing.spacing32,
          ),
          children: [
            ..._who(context, member),
            const SizedBox(height: AppSpacing.spacing24),
            if (!member.blocked) _friendship(context, member, online: online),
            ..._manage(context, detail.group, member, online: online),
            if (!member.blocked && online) _safety(context, member),
          ],
        ),
      );
    },
  );

  List<Widget> _who(BuildContext context, GroupMember member) {
    final l10n = context.l10n;
    final username = member.username;
    final role = groupRoleLabel(l10n, member.role);
    return [
      if (!member.blocked) ...[
        Center(
          child: PersonAvatar(
            id: member.id,
            name: member.name,
            imageUrl: member.avatarUrl,
            color: member.color,
            size: 88,
          ),
        ),
        const SizedBox(height: AppSpacing.spacing12),
      ],
      Semantics(
        header: true,
        child: Text(
          member.blocked ? l10n.groupBlockedPerson : member.name,
          textAlign: TextAlign.center,
          style: context.typography.title1.copyWith(
            color: context.appColors.label,
          ),
        ),
      ),
      if (username != null && username.isNotEmpty)
        Text(
          '@$username',
          textAlign: TextAlign.center,
          style: context.typography.subheadline.copyWith(
            color: context.appColors.labelSecondary,
          ),
        ),
      if (role != null) ...[
        const SizedBox(height: AppSpacing.spacing8),
        Center(
          child: GroupPill(
            label: role,
            tone: member.role.isOwner ? GoalTone.sage : null,
          ),
        ),
      ],
    ];
  }

  Widget _friendship(
    BuildContext context,
    GroupMember member, {
    required bool online,
  }) {
    final l10n = context.l10n;
    if (member.isFriend) {
      return KairoButton(
        label: l10n.groupSeeProfile,
        expand: true,
        onPressed: () {
          Navigator.of(context).pop();
          onProfile();
        },
      );
    }
    return BlocBuilder<SocialBloc, SocialState>(
      builder: (context, social) {
        final request = social.requests
            .where((r) => r.from.id == member.id)
            .firstOrNull;
        final asked = social.sentIds.contains(member.id);
        return KairoButton(
          label: !online
              ? l10n.needsConnection
              : asked
              ? l10n.pending
              : request != null
              ? l10n.acceptRequestFrom(member.name)
              : l10n.addFriend,
          icon: online && !asked ? CupertinoIcons.person_add : null,
          expand: true,
          onPressed: !online || asked
              ? null
              : () {
                  context.read<SocialBloc>().add(
                    request != null
                        ? FriendRequestAnswered(request, accept: true)
                        : FriendRequestSent(
                            Person(
                              id: member.id,
                              displayName: member.displayName,
                              username: member.username,
                              avatarUrl: member.avatarUrl,
                            ),
                          ),
                  );
                  // Its notice shows under a sheet.
                  Navigator.of(context).pop();
                },
        );
      },
    );
  }

  List<Widget> _manage(
    BuildContext context,
    Group group,
    GroupMember member, {
    required bool online,
  }) {
    final l10n = context.l10n;
    final cubit = context.read<GroupCubit>();
    final admin = member.role == GroupRole.admin;
    return [
      if (group.role.isOwner && !member.blocked) ...[
        const SizedBox(height: AppSpacing.spacing8),
        KairoButton(
          label: admin ? l10n.groupUnmakeAdmin : l10n.groupMakeAdmin,
          variant: KairoButtonVariant.tinted,
          expand: true,
          onPressed: online
              ? () => unawaited(
                  _act(
                    context,
                    () => cubit.setRole(
                      member.id,
                      admin ? GroupRole.member : GroupRole.admin,
                    ),
                  ),
                )
              : null,
        ),
        const SizedBox(height: AppSpacing.spacing8),
        KairoButton(
          label: l10n.groupHandOver,
          variant: KairoButtonVariant.plain,
          expand: true,
          onPressed: online
              ? () => unawaited(
                  _act(
                    context,
                    () => cubit.setRole(member.id, GroupRole.owner),
                    title: l10n.groupHandOverQuestion(member.name),
                    body: l10n.groupHandOverHint,
                    action: l10n.groupHandOver,
                    destructive: false,
                  ),
                )
              : null,
        ),
      ],
      if (group.role.canRemove(member.role))
        KairoButton(
          label: l10n.groupRemove,
          variant: KairoButtonVariant.plain,
          destructive: true,
          expand: true,
          onPressed: online
              ? () => unawaited(
                  _act(
                    context,
                    () => cubit.remove(member.id),
                    title: member.blocked
                        ? l10n.groupRemoveBlockedQuestion
                        : l10n.groupRemoveQuestion(member.name),
                    body: l10n.groupRemoveHint,
                    action: l10n.groupRemove,
                  ),
                )
              : null,
        ),
    ];
  }

  Widget _safety(BuildContext context, GroupMember member) {
    final l10n = context.l10n;
    Future<void> run(
      Future<bool> Function(
        BuildContext, {
        required String userId,
        required String name,
      })
      ask,
    ) async {
      final navigator = Navigator.of(context);
      final blocked = await ask(context, userId: member.id, name: member.name);
      if (blocked && navigator.mounted) navigator.pop();
    }

    return Wrap(
      alignment: WrapAlignment.center,
      children: [
        KairoButton(
          label: l10n.report,
          variant: KairoButtonVariant.plain,
          destructive: true,
          onPressed: () => unawaited(run(reportPerson)),
        ),
        KairoButton(
          label: l10n.block,
          variant: KairoButtonVariant.plain,
          destructive: true,
          onPressed: () => unawaited(run(confirmBlock)),
        ),
      ],
    );
  }

  /// Asks first when there is a [title], does it and closes the sheet.
  Future<void> _act(
    BuildContext context,
    Future<Failure?> Function() work, {
    String? title,
    String body = '',
    String action = '',
    bool destructive = true,
  }) async {
    if (title != null) {
      final yes = await confirmGroup(
        context,
        title: title,
        body: body,
        action: action,
        destructive: destructive,
      );
      if (!yes || !context.mounted) return;
    }
    final navigator = Navigator.of(context);
    final worked = await runGroupAction(context, work);
    if (worked && context.mounted) navigator.pop();
  }
}
