import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import '../../../../app/theme/app_spacing.dart';
import '../../../../core/extensions/context_extensions.dart';
import '../../../../core/widgets/empty_state.dart';
import '../../../../core/widgets/kairo_button.dart';
import '../../../../core/widgets/kairo_card.dart';
import '../../../../core/widgets/kairo_entrance.dart';
import '../../../../core/widgets/kairo_loader.dart';
import '../../../../core/widgets/kairo_round_button.dart';
import '../../../../core/widgets/kairo_tab_bar.dart';
import '../../../../core/widgets/offline_state.dart';
import '../../../../core/widgets/online_builder.dart';
import '../../../tasks/domain/entities/task_entity.dart';
import '../../../tasks/presentation/bloc/tasks_bloc.dart';
import '../../../tasks/presentation/widgets/sync_status_pill.dart';
import '../../../tasks/presentation/widgets/task_feedback.dart';
import '../../domain/shared_tasks.dart';
import '../bloc/social_bloc.dart';
import '../cubit/friends_focus_cubit.dart';
import '../widgets/friends_strip.dart';
import '../widgets/incoming_request.dart';
import '../widgets/shared_task_card.dart';
import '../widgets/social_sheets.dart';

/// Amigos, inside the Muro (docs/specs/groups-goals/SPEC-feed.md): requests,
/// friends, and the tasks you share, with a nudge and a focus session for
/// each. Its blocs come from `SocialScope`.
class FriendsPage extends StatelessWidget {
  const FriendsPage({super.key, this.friendRequest});

  /// A friend to open right away (a tap on "Ana accepted your request").
  final FriendRequestedOpen? friendRequest;

  @override
  Widget build(BuildContext context) =>
      _OpensFriend(request: friendRequest, child: const FriendsView());
}

/// `/social/friends?friend=<id>&at=<time>`: open this friend's sheet once.
class FriendRequestedOpen {
  const FriendRequestedOpen(this.friendId, this.at);

  static FriendRequestedOpen? fromQuery(Map<String, String> query) {
    final id = query['friend'];
    return id == null ? null : FriendRequestedOpen(id, query['at'] ?? '');
  }

  final String friendId;

  /// Tells one tap from the next.
  final String at;
}

/// Opens the requested friend as soon as the list has them.
class _OpensFriend extends StatefulWidget {
  const _OpensFriend({required this.request, required this.child});

  final FriendRequestedOpen? request;
  final Widget child;

  @override
  State<_OpensFriend> createState() => _OpensFriendState();
}

class _OpensFriendState extends State<_OpensFriend> {
  /// The last request already opened.
  String? _done;

  @override
  void initState() {
    super.initState();
    _tryLater();
  }

  @override
  void didUpdateWidget(_OpensFriend old) {
    super.didUpdateWidget(old);
    _tryLater();
  }

  void _tryLater() => WidgetsBinding.instance.addPostFrameCallback((_) {
    if (mounted) _try(context.read<SocialBloc>().state);
  });

  void _try(SocialState state) {
    final request = widget.request;
    if (request == null || request.at == _done) return;
    final friend = state.friends
        .where((f) => f.id == request.friendId)
        .firstOrNull;
    if (friend == null) return;
    _done = request.at;
    openFriendSheet(context, friend);
  }

  @override
  Widget build(BuildContext context) => BlocListener<SocialBloc, SocialState>(
    listenWhen: (a, b) => a.friends != b.friends,
    listener: (_, state) => _try(state),
    child: widget.child,
  );
}

class FriendsView extends StatelessWidget {
  const FriendsView({super.key, this.now});

  /// Fixed in goldens; otherwise the current time.
  final DateTime? now;

  @override
  Widget build(BuildContext context) {
    return TaskFeedbackListener(
      child: Scaffold(
        backgroundColor: context.appColors.background,
        body: SafeArea(
          bottom: false,
          child: DefaultTextStyle.merge(
            style: TextStyle(color: context.appColors.label),
            child: BlocBuilder<SocialBloc, SocialState>(
              builder: (context, social) => switch (social.status) {
                SocialStatus.loading => const Center(child: KairoLoader()),
                SocialStatus.failure => _loadError(context),
                SocialStatus.offline => const OfflineState(),
                SocialStatus.ready => BlocBuilder<TasksBloc, TasksState>(
                  buildWhen: (a, b) => a.tasks != b.tasks,
                  builder: (context, tasks) => OnlineBuilder(
                    builder: (context, online) => _content(
                      context,
                      social,
                      sharedTasks(tasks.tasks),
                      online: online,
                    ),
                  ),
                ),
              },
            ),
          ),
        ),
      ),
    );
  }

  Widget _content(
    BuildContext context,
    SocialState state,
    List<TaskEntity> shared, {
    required bool online,
  }) {
    final l10n = context.l10n;
    final bloc = context.read<SocialBloc>();
    final time = now ?? DateTime.now();
    final bottom = math.max(
      MediaQuery.paddingOf(context).bottom,
      KairoTabBar.contentPadding(context),
    );

    final sections = <Widget>[
      Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _Header(
            count: state.friends.length,
            onAdd: online ? () => openAddFriendSheet(context) : null,
          ),
          const SyncStatusPill(),
        ],
      ),
      for (final r in state.requests)
        IncomingRequest(key: ValueKey('request-${r.id}'), request: r),
      if (state.friends.isEmpty)
        KairoCard(
          child: EmptyState(
            icon: CupertinoIcons.person_2,
            title: l10n.noFriendsTitle,
            message: l10n.friendsNone,
            action: KairoButton(
              label: l10n.addFriend,
              icon: CupertinoIcons.person_add,
              variant: KairoButtonVariant.tinted,
              onPressed: online ? () => openAddFriendSheet(context) : null,
            ),
          ),
        )
      else
        BlocBuilder<FriendsFocusCubit, FriendsFocusState>(
          builder: (context, focus) => FriendsStrip(
            friends: state.friends,
            focusing: focus.focusing,
            onOpen: (f) => openFriendSheet(context, f),
          ),
        ),
      if (state.friends.isNotEmpty) ...[
        Padding(
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.spacing4,
            AppSpacing.spacing8,
            AppSpacing.spacing4,
            0,
          ),
          child: Semantics(
            header: true,
            child: Text(l10n.doingTogether, style: context.typography.title2),
          ),
        ),
        if (shared.isEmpty)
          KairoCard(
            child: EmptyState(
              icon: CupertinoIcons.hand_raised,
              title: l10n.doingTogetherEmpty,
              message: l10n.doingTogetherEmptyHint,
            ),
          )
        else
          for (final t in shared)
            SharedTaskCard(
              key: ValueKey('shared-${t.id}'),
              task: t,
              now: time,
              nudged: state.nudged.contains(t.id),
              onNudge: online
                  ? () {
                      unawaited(HapticFeedback.selectionClick());
                      bloc.add(NudgeSent(t));
                    }
                  : null,
              onFocus: () => context.push('/focus', extra: t),
              onOpen: () => showTaskDetail(context, t),
            ),
      ],
    ];

    return RefreshIndicator.adaptive(
      onRefresh: () {
        final done = Completer<void>();
        bloc.add(SocialRefreshed(done));
        return done.future;
      },
      child: ListView.separated(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: EdgeInsets.fromLTRB(
          AppSpacing.screenMargin,
          AppSpacing.spacing12,
          AppSpacing.screenMargin,
          bottom,
        ),
        itemCount: sections.length,
        separatorBuilder: (_, _) =>
            const SizedBox(height: AppSpacing.spacing12),
        itemBuilder: (context, i) =>
            KairoEntrance(index: i.clamp(0, 5), child: sections[i]),
      ),
    );
  }

  Widget _loadError(BuildContext context) {
    final l10n = context.l10n;
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.screenMargin),
        child: EmptyState(
          icon: CupertinoIcons.exclamationmark_triangle,
          title: l10n.socialLoadError,
          action: KairoButton(
            label: l10n.tryAgain,
            variant: KairoButtonVariant.tinted,
            onPressed: () =>
                context.read<SocialBloc>().add(const SocialStarted()),
          ),
        ),
      ),
    );
  }
}

class _Header extends StatelessWidget {
  const _Header({required this.count, required this.onAdd});

  final int count;

  /// Null while offline: finding people needs the network.
  final VoidCallback? onAdd;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final colors = context.appColors;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.spacing4),
      child: Row(
        children: [
          if (Navigator.canPop(context)) ...[
            KairoRoundButton(
              icon: CupertinoIcons.chevron_back,
              label: MaterialLocalizations.of(context).backButtonTooltip,
              onPressed: () => Navigator.maybePop(context),
            ),
            const SizedBox(width: AppSpacing.spacing12),
          ],
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  l10n.togetherPeople(count),
                  style: context.typography.subheadline.copyWith(
                    color: colors.labelSecondary,
                  ),
                ),
                Semantics(
                  header: true,
                  child: Text(
                    l10n.friends,
                    style: context.typography.largeTitle,
                  ),
                ),
              ],
            ),
          ),
          KairoRoundButton(
            icon: CupertinoIcons.person_add,
            label: l10n.addFriend,
            onPressed: onAdd,
          ),
        ],
      ),
    );
  }
}
