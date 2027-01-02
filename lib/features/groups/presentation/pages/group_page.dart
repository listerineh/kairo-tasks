import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import '../../../../app/di/injection.dart';
import '../../../../app/theme/app_spacing.dart';
import '../../../../core/errors/failures.dart';
import '../../../../core/extensions/context_extensions.dart';
import '../../../../core/widgets/empty_state.dart';
import '../../../../core/widgets/kairo_button.dart';
import '../../../../core/widgets/kairo_loader.dart';
import '../../../../core/widgets/kairo_round_button.dart';
import '../../../../core/widgets/kairo_tab_bar.dart';
import '../../../../core/widgets/offline_state.dart';
import '../../../../core/widgets/online_builder.dart';
import '../../../feed/presentation/widgets/feed_links.dart';
import '../../../goals/domain/entities/goal.dart';
import '../../../safety/domain/entities/report.dart';
import '../../../safety/presentation/widgets/report_sheet.dart';
import '../../../social/presentation/widgets/person_avatar.dart';
import '../../domain/entities/group.dart';
import '../../domain/repositories/groups_repository.dart';
import '../cubit/group_cubit.dart';
import '../group_copy.dart';
import '../widgets/confirm_group.dart';
import '../widgets/group_avatar.dart';
import '../widgets/group_form_sheet.dart';
import '../widgets/group_header.dart';
import '../widgets/group_invite_sheet.dart';
import '../widgets/group_list_row.dart';
import '../widgets/group_member_sheet.dart';

/// `/social/group/<id>` (docs/specs/groups-goals/SPEC-groups.md). Its social
/// bloc comes from `SocialScope`.
class GroupPage extends StatelessWidget {
  const GroupPage({required this.id, super.key});

  final String id;

  @override
  Widget build(BuildContext context) => BlocProvider(
    create: (_) => GroupCubit(getIt<GroupsRepository>(), id),
    child: const GroupView(),
  );
}

class GroupView extends StatefulWidget {
  const GroupView({super.key});

  @override
  State<GroupView> createState() => _GroupViewState();
}

class _GroupViewState extends State<GroupView> {
  bool _onScreen = false;

  GroupCubit get _cubit => context.read<GroupCubit>();

  /// Reads the group each time the page comes to the front.
  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final onScreen = TickerMode.valuesOf(context).enabled;
    if (onScreen && !_onScreen) unawaited(_cubit.load());
    _onScreen = onScreen;
  }

  void _back() =>
      context.canPop() ? context.pop() : context.go('/social/friends');

  @override
  Widget build(BuildContext context) => BlocBuilder<GroupCubit, GroupState>(
    builder: (context, state) {
      final detail = state.detail;
      return Scaffold(
        backgroundColor: context.appColors.background,
        body: detail == null
            ? _NotHere(status: state.status, onBack: _back)
            : _group(detail),
      );
    },
  );

  Widget _group(GroupDetail detail) {
    final l10n = context.l10n;
    final me = detail.group.role;
    return RefreshIndicator.adaptive(
      onRefresh: _cubit.load,
      edgeOffset: MediaQuery.paddingOf(context).top,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: EdgeInsets.only(
          bottom: math.max(
            MediaQuery.paddingOf(context).bottom,
            KairoTabBar.contentPadding(context),
          ),
        ),
        children: [
          OnlineBuilder(
            builder: (context, online) => GroupHeader(
              detail: detail,
              onBack: _back,
              onMore: online ? () => unawaited(_more(detail)) : null,
              onInvite: me.canManage ? () => showGroupInvite(context) : null,
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.screenMargin + AppSpacing.spacing4,
              AppSpacing.spacing24,
              AppSpacing.screenMargin,
              AppSpacing.spacing8,
            ),
            child: Semantics(
              header: true,
              child: Text(
                l10n.groupPeopleTitle,
                style: context.typography.title2.copyWith(
                  color: context.appColors.label,
                ),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(
              horizontal: AppSpacing.screenMargin,
            ),
            child: GroupListCard(
              children: [for (final m in detail.members) _member(m, me)],
            ),
          ),
        ],
      ),
    );
  }

  Widget _member(GroupMember m, GroupRole me) {
    final l10n = context.l10n;
    final role = groupRoleLabel(l10n, m.role);
    void profile() => openPerson(context, m.id);
    void sheet() => showGroupMember(context, m, onProfile: profile);
    final manages = !m.isMe && me.canRemove(m.role);
    final name = m.blocked
        ? l10n.groupBlockedPerson
        : m.isMe
        ? l10n.groupYou
        : m.name;
    return GroupListRow(
      key: ValueKey('member-${m.id}'),
      leading: m.blocked
          ? Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(
                color: context.appColors.fill,
                shape: BoxShape.circle,
              ),
              child: Icon(
                CupertinoIcons.nosign,
                size: 18,
                color: context.appColors.labelSecondary,
              ),
            )
          : PersonAvatar(
              id: m.id,
              name: m.name,
              imageUrl: m.avatarUrl,
              color: m.color,
              size: 40,
            ),
      title: name,
      subtitle: m.username == null ? null : '@${m.username}',
      pill: role == null
          ? null
          : GroupPill(label: role, tone: m.role.isOwner ? GoalTone.sage : null),
      onTap: m.isMe
          ? null
          : m.isFriend
          ? profile
          : sheet,
      // A friend's row opens their profile, so managing them goes apart.
      action: manages && m.isFriend
          ? IconButton(
              tooltip: l10n.moreOptionsFor(name),
              constraints: const BoxConstraints(
                minWidth: AppSpacing.minTouchTarget,
                minHeight: AppSpacing.minTouchTarget,
              ),
              onPressed: sheet,
              icon: Icon(
                CupertinoIcons.ellipsis,
                size: 20,
                color: context.appColors.labelSecondary,
              ),
            )
          : null,
    );
  }

  Future<void> _more(GroupDetail detail) async {
    final l10n = context.l10n;
    final group = detail.group;
    final pick = await showCupertinoModalPopup<VoidCallback>(
      context: context,
      builder: (popup) {
        Widget option(
          String label,
          VoidCallback run, {
          bool destructive = false,
        }) => CupertinoActionSheetAction(
          isDestructiveAction: destructive,
          onPressed: () => Navigator.of(popup).pop(run),
          child: Text(label),
        );
        return CupertinoActionSheet(
          title: Text(group.name),
          actions: [
            if (group.role.canManage)
              option(l10n.groupEdit, () => unawaited(_edit(group))),
            if (!group.role.isOwner)
              option(
                l10n.groupReport,
                () => unawaited(
                  showReportSheet(
                    context,
                    ReportTarget(
                      kind: ReportKind.group,
                      id: group.id,
                      personName: '',
                    ),
                  ),
                ),
              ),
            option(
              l10n.groupLeave,
              () => unawaited(_leave(detail)),
              destructive: true,
            ),
            if (group.role.isOwner)
              option(
                l10n.groupDelete,
                () => unawaited(_delete(group)),
                destructive: true,
              ),
          ],
          cancelButton: CupertinoActionSheetAction(
            onPressed: () => Navigator.of(popup).pop(),
            child: Text(l10n.cancel),
          ),
        );
      },
    );
    if (mounted) pick?.call();
  }

  Future<void> _edit(Group group) =>
      showGroupForm(context, group: group, save: _cubit.edit);

  Future<void> _leave(GroupDetail detail) {
    final l10n = context.l10n;
    final heir = detail.members
        .where((m) => m.id == detail.heir)
        .firstOrNull
        ?.name;
    return _goodbye(
      title: l10n.groupLeaveQuestion(detail.group.name),
      body: !detail.group.role.isOwner
          ? l10n.groupLeaveHint
          : heir == null
          ? l10n.groupLeaveLast
          : l10n.groupLeaveHeir(heir),
      action: l10n.groupLeave,
      work: _cubit.leave,
    );
  }

  Future<void> _delete(Group group) => _goodbye(
    title: context.l10n.groupDeleteQuestion(group.name),
    body: context.l10n.groupDeleteHint,
    action: context.l10n.groupDelete,
    work: _cubit.delete,
  );

  /// Asks, does it and leaves the page.
  Future<void> _goodbye({
    required String title,
    required String body,
    required String action,
    required Future<Failure?> Function() work,
  }) async {
    final yes = await confirmGroup(
      context,
      title: title,
      body: body,
      action: action,
    );
    if (!yes || !mounted) return;
    final worked = await runGroupAction(context, work);
    if (worked && mounted) _back();
  }
}

/// Without a group to show: on its way, out of reach, or not there for me.
class _NotHere extends StatelessWidget {
  const _NotHere({required this.status, required this.onBack});

  final GroupStatus status;
  final VoidCallback onBack;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return SafeArea(
      bottom: false,
      child: Stack(
        children: [
          Center(
            child: switch (status) {
              GroupStatus.loading || GroupStatus.ready => const KairoLoader(),
              GroupStatus.offline => const OfflineState(),
              // The same words whatever the reason.
              GroupStatus.gone => EmptyState(
                icon: CupertinoIcons.person_3,
                title: l10n.groupGone,
              ),
              GroupStatus.failure => EmptyState(
                icon: CupertinoIcons.exclamationmark_triangle,
                title: l10n.groupLoadError,
                action: KairoButton(
                  label: l10n.tryAgain,
                  variant: KairoButtonVariant.tinted,
                  onPressed: () => unawaited(context.read<GroupCubit>().load()),
                ),
              ),
            },
          ),
          Padding(
            padding: const EdgeInsets.symmetric(
              horizontal: AppSpacing.screenMargin,
              vertical: AppSpacing.spacing12,
            ),
            child: KairoRoundButton(
              icon: CupertinoIcons.chevron_back,
              label: MaterialLocalizations.of(context).backButtonTooltip,
              onPressed: onBack,
            ),
          ),
        ],
      ),
    );
  }
}
