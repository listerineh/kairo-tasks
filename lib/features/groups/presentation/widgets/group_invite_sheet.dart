import 'dart:async';

import 'package:flutter/cupertino.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../app/di/injection.dart';
import '../../../../app/theme/app_spacing.dart';
import '../../../../core/extensions/context_extensions.dart';
import '../../../../core/widgets/kairo_button.dart';
import '../../../../core/widgets/kairo_card.dart';
import '../../../../core/widgets/kairo_sheet.dart';
import '../../../../core/widgets/online_builder.dart';
import '../../../goals/domain/entities/goal.dart';
import '../../../social/domain/entities/friend.dart';
import '../../../social/presentation/bloc/social_bloc.dart';
import '../../../social/presentation/widgets/person_avatar.dart';
import '../../domain/entities/group.dart';
import '../../domain/services/link_sharer.dart';
import '../cubit/group_cubit.dart';
import '../group_copy.dart';
import 'confirm_group.dart';
import 'group_avatar.dart';
import 'group_list_row.dart';

void showGroupInvite(BuildContext context) {
  final group = context.read<GroupCubit>();
  final social = context.read<SocialBloc>();
  unawaited(
    showKairoSheet<void>(
      context: context,
      detents: const [KairoSheetDetent.large],
      builder: (context, controller) => MultiBlocProvider(
        providers: [
          BlocProvider.value(value: group),
          BlocProvider.value(value: social),
        ],
        child: GroupInviteSheet(
          controller: controller,
          sharer: getIt<LinkSharer>(),
        ),
      ),
    ),
  );
}

/// The link, and my friends who are not in the group yet.
class GroupInviteSheet extends StatelessWidget {
  const GroupInviteSheet({
    required this.controller,
    required this.sharer,
    super.key,
  });

  final ScrollController controller;
  final LinkSharer sharer;

  @override
  Widget build(BuildContext context) => BlocBuilder<GroupCubit, GroupState>(
    builder: (context, state) {
      final detail = state.detail;
      if (detail == null) return const SizedBox.shrink();
      final l10n = context.l10n;
      final type = context.typography;
      final colors = context.appColors;
      final quiet = type.subheadline.copyWith(color: colors.labelSecondary);
      final inside = {for (final m in detail.members) m.id};
      final full = detail.group.people >= Group.maxPeople;
      return ListView(
        controller: controller,
        padding: const EdgeInsets.fromLTRB(
          AppSpacing.screenMargin,
          AppSpacing.spacing8,
          AppSpacing.screenMargin,
          AppSpacing.spacing32,
        ),
        children: [
          Semantics(
            header: true,
            child: Text(
              l10n.groupInviteTo(detail.group.name),
              style: type.title1.copyWith(color: colors.label),
            ),
          ),
          const SizedBox(height: AppSpacing.spacing16),
          if (full)
            Text(l10n.groupFull, style: quiet)
          else ...[
            _LinkCard(group: detail.group, sharer: sharer),
            const SizedBox(height: AppSpacing.spacing20),
            Semantics(
              header: true,
              child: Text(
                l10n.friends,
                style: type.headline.copyWith(color: colors.label),
              ),
            ),
            const SizedBox(height: AppSpacing.spacing8),
            BlocBuilder<SocialBloc, SocialState>(
              buildWhen: (a, b) => a.friends != b.friends,
              builder: (context, social) {
                final friends = [
                  for (final f in social.friends)
                    if (!inside.contains(f.id)) f,
                ];
                if (friends.isEmpty) {
                  return Text(l10n.groupNobodyToInvite, style: quiet);
                }
                return GroupListCard(
                  children: [
                    for (final f in friends)
                      _FriendRow(
                        key: ValueKey('invite-${f.id}'),
                        friend: f,
                        invited: detail.invited.contains(f.id),
                      ),
                  ],
                );
              },
            ),
          ],
        ],
      );
    },
  );
}

class _LinkCard extends StatefulWidget {
  const _LinkCard({required this.group, required this.sharer});

  final Group group;
  final LinkSharer sharer;

  @override
  State<_LinkCard> createState() => _LinkCardState();
}

class _LinkCardState extends State<_LinkCard> {
  bool _busy = false;

  /// Gets the link, a new one with [renew], and shares it.
  Future<void> _share({bool renew = false}) async {
    final l10n = context.l10n;
    final box = context.findRenderObject() as RenderBox?;
    final origin = box == null
        ? null
        : box.localToGlobal(Offset.zero) & box.size;
    setState(() => _busy = true);
    await runGroupAction(context, () async {
      final result = await context.read<GroupCubit>().link(renew: renew);
      return result.fold((failure) => failure, (link) {
        unawaited(
          widget.sharer.share(
            l10n.groupShareText(widget.group.name, '${link.uri}'),
            origin: origin,
          ),
        );
        return null;
      });
    });
    if (mounted) setState(() => _busy = false);
  }

  Future<void> _renew() async {
    final l10n = context.l10n;
    final yes = await confirmGroup(
      context,
      title: l10n.groupRenewQuestion,
      body: l10n.groupRenewHint,
      action: l10n.groupRenew,
      destructive: false,
    );
    if (yes && mounted) await _share(renew: true);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final type = context.typography;
    final colors = context.appColors;
    return KairoCard(
      child: OnlineBuilder(
        builder: (context, online) => Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              l10n.groupWithLink,
              style: type.headline.copyWith(color: colors.label),
            ),
            const SizedBox(height: AppSpacing.spacing4),
            Text(
              l10n.groupWithLinkHint,
              style: type.subheadline.copyWith(color: colors.labelSecondary),
            ),
            const SizedBox(height: AppSpacing.spacing12),
            KairoButton(
              label: online ? l10n.groupShareLink : l10n.needsConnection,
              icon: online ? CupertinoIcons.link : null,
              expand: true,
              loading: _busy,
              onPressed: online ? () => unawaited(_share()) : null,
            ),
            KairoButton(
              label: l10n.groupRenew,
              variant: KairoButtonVariant.plain,
              expand: true,
              onPressed: online && !_busy ? () => unawaited(_renew()) : null,
            ),
          ],
        ),
      ),
    );
  }
}

class _FriendRow extends StatefulWidget {
  const _FriendRow({required this.friend, required this.invited, super.key});

  final Friend friend;
  final bool invited;

  @override
  State<_FriendRow> createState() => _FriendRowState();
}

class _FriendRowState extends State<_FriendRow> {
  bool _sent = false;

  Future<void> _invite() async {
    setState(() => _sent = true);
    final worked = await runGroupAction(
      context,
      () => context.read<GroupCubit>().invite(widget.friend.id),
    );
    if (!worked && mounted) setState(() => _sent = false);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final friend = widget.friend;
    final username = friend.username;
    return GroupListRow(
      leading: PersonAvatar(
        id: friend.id,
        name: friend.name,
        imageUrl: friend.avatarUrl,
        color: friend.color,
        size: 40,
      ),
      title: friend.name,
      subtitle: username == null ? null : '@$username',
      pill: widget.invited || _sent
          ? GroupPill(label: l10n.groupInvited)
          : null,
      action: widget.invited || _sent
          ? null
          : OnlineBuilder(
              builder: (context, online) => Semantics(
                button: true,
                enabled: online,
                label: l10n.groupInviteName(friend.name),
                excludeSemantics: true,
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: online ? () => unawaited(_invite()) : null,
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(
                      minWidth: AppSpacing.minTouchTarget,
                      minHeight: AppSpacing.minTouchTarget,
                    ),
                    child: Center(
                      widthFactor: 1,
                      heightFactor: 1,
                      child: Opacity(
                        opacity: online ? 1 : 0.4,
                        child: GroupPill(
                          label: l10n.groupInvite,
                          tone: GoalTone.sage,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
    );
  }
}
