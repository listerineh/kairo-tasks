import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import '../../../../app/di/injection.dart';
import '../../../../app/theme/app_motion.dart';
import '../../../../app/theme/app_spacing.dart';
import '../../../../core/extensions/context_extensions.dart';
import '../../../../core/widgets/empty_state.dart';
import '../../../../core/widgets/kairo_button.dart';
import '../../../../core/widgets/kairo_card.dart';
import '../../../../core/widgets/kairo_loader.dart';
import '../../../../core/widgets/kairo_round_button.dart';
import '../../../../core/widgets/kairo_sheet.dart';
import '../../../../core/widgets/kairo_tab_bar.dart';
import '../../../../core/widgets/offline_state.dart';
import '../../../../core/widgets/online_builder.dart';
import '../../../../core/widgets/pressable.dart';
import '../../../profile/domain/entities/profile.dart';
import '../../../profile/presentation/cubit/profile_cubit.dart';
import '../../../profile/presentation/widgets/activity_visibility_sheet.dart';
import '../../../social/domain/entities/friend.dart';
import '../../../social/presentation/bloc/social_bloc.dart';
import '../../../social/presentation/cubit/friends_focus_cubit.dart';
import '../../../social/presentation/widgets/incoming_request.dart';
import '../../../social/presentation/widgets/social_sheets.dart';
import '../../../tasks/presentation/bloc/tasks_bloc.dart';
import '../../../tasks/presentation/widgets/sync_status_pill.dart';
import '../../../tasks/presentation/widgets/task_feedback.dart';
import '../../domain/entities/feed_item.dart';
import '../bloc/feed_bloc.dart';
import '../widgets/feed_card.dart';
import '../widgets/reactors_sheet.dart';

/// The Muro (docs/specs/groups-goals/SPEC-feed.md): what friends achieve,
/// one card each, newest first. Its social blocs come from `SocialScope`.
class FeedScreen extends StatelessWidget {
  const FeedScreen({super.key});

  @override
  Widget build(BuildContext context) => MultiBlocProvider(
    providers: [
      BlocProvider(create: (_) => getIt<FeedBloc>()),
      BlocProvider(create: (_) => getIt<ProfileCubit>()..load()),
    ],
    child: const FeedView(),
  );
}

const _gap = EdgeInsets.only(top: AppSpacing.spacing12);

class FeedView extends StatefulWidget {
  const FeedView({super.key, this.now});

  /// Fixed in goldens; otherwise the current time.
  final DateTime? now;

  @override
  State<FeedView> createState() => _FeedViewState();
}

class _FeedViewState extends State<FeedView> {
  final _scroll = ScrollController();
  late final AppLifecycleListener _lifecycle;

  /// On the tab in front, with nothing pushed over it.
  bool _onScreen = false;

  /// How far from the end the next page is asked for.
  static const _endMargin = 800.0;

  FeedBloc get _bloc => context.read<FeedBloc>();
  bool get _atTop => !_scroll.hasClients || _scroll.offset <= 8;

  @override
  void initState() {
    super.initState();
    _scroll.addListener(_onScroll);
    _lifecycle = AppLifecycleListener(
      onShow: () => _onScreen ? _opened() : null,
      onHide: () => _onScreen ? _bloc.add(const FeedClosed()) : null,
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // Off in a hidden tab and under another page.
    final onScreen = TickerMode.valuesOf(context).enabled;
    if (onScreen == _onScreen) return;
    _onScreen = onScreen;
    if (onScreen) {
      _opened();
    } else {
      _bloc.add(const FeedClosed());
    }
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    _scroll.dispose();
    super.dispose();
  }

  void _opened() => _bloc.add(FeedOpened(atTop: _atTop));

  void _onScroll() {
    final state = _bloc.state;
    if (state.next == null || state.more != FeedMore.idle) return;
    if (_scroll.position.extentAfter < _endMargin) {
      _bloc.add(const FeedEndReached());
    }
  }

  Future<void> _refresh() {
    final done = Completer<void>();
    _bloc.add(FeedRefreshed(done));
    context.read<SocialBloc>().add(const SocialRefreshed());
    return done.future;
  }

  void _showNews() {
    unawaited(HapticFeedback.selectionClick());
    if (_scroll.hasClients) {
      final motion = context.motion;
      if (motion.reduced) {
        _scroll.jumpTo(0);
      } else {
        unawaited(
          _scroll.animateTo(
            0,
            duration: motion.duration(KairoSpring.smooth),
            curve: motion.curve(KairoSpring.smooth),
          ),
        );
      }
    }
    _bloc.add(const FeedRefreshed());
  }

  @override
  Widget build(BuildContext context) => MultiBlocListener(
    listeners: [
      // Someone became, or stopped being, a friend.
      BlocListener<SocialBloc, SocialState>(
        listenWhen: (a, b) =>
            a.status == SocialStatus.ready &&
            !_samePeople(a.friends, b.friends),
        listener: (_, _) => _bloc.add(const FeedAudienceChanged()),
      ),
      // My own cards follow what I share.
      BlocListener<ProfileCubit, ProfileState>(
        listenWhen: (a, b) =>
            a.profile != null &&
            a.profile!.activityVisibility != b.profile?.activityVisibility,
        listener: (_, _) => _bloc.add(const FeedAudienceChanged()),
      ),
      // A first page shorter than the screen never scrolls.
      BlocListener<FeedBloc, FeedState>(
        listenWhen: (a, b) => a.items != b.items,
        listener: (_, _) => WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted && _scroll.hasClients) _onScroll();
        }),
      ),
    ],
    child: TaskFeedbackListener(
      child: Scaffold(
        backgroundColor: context.appColors.background,
        body: SafeArea(
          bottom: false,
          child: DefaultTextStyle.merge(
            style: TextStyle(color: context.appColors.label),
            child: BlocBuilder<FeedBloc, FeedState>(
              builder: (context, feed) => Stack(
                children: [
                  BlocBuilder<SocialBloc, SocialState>(
                    builder: (context, social) =>
                        _content(context, feed, social),
                  ),
                  Align(
                    alignment: Alignment.topCenter,
                    child: _NewsPill(shown: feed.hasNews, onTap: _showNews),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    ),
  );

  static bool _samePeople(List<Friend> a, List<Friend> b) =>
      a.length == b.length &&
      a.map((f) => f.id).toSet().containsAll(b.map((f) => f.id));

  Widget _content(BuildContext context, FeedState feed, SocialState social) {
    final top = _top(context, feed, social);
    final items = feed.items;
    final friends = {for (final f in social.friends) f.id: f};
    final now = widget.now ?? DateTime.now();
    final bottom = math.max(
      MediaQuery.paddingOf(context).bottom,
      KairoTabBar.contentPadding(context),
    );
    final hasEnd = feed.next != null;

    return RefreshIndicator.adaptive(
      onRefresh: _refresh,
      child: ListView.separated(
        controller: _scroll,
        physics: const AlwaysScrollableScrollPhysics(),
        padding: EdgeInsets.fromLTRB(
          AppSpacing.screenMargin,
          AppSpacing.spacing12,
          AppSpacing.screenMargin,
          bottom,
        ),
        itemCount: 1 + items.length + (hasEnd ? 1 : 0),
        separatorBuilder: (_, _) =>
            const SizedBox(height: AppSpacing.spacing12),
        itemBuilder: (context, i) {
          if (i == 0) return top;
          final index = i - 1;
          if (index == items.length) return _End(more: feed.more);
          final item = items[index];
          final friend = friends[item.actor.id];
          return FeedCard(
            key: ValueKey(item.id),
            item: item,
            now: now,
            color: friend?.color,
            onPerson: friend == null
                ? null
                : () => openFriendSheet(context, friend),
            onOpen: _opener(context, item),
            onReact: (kind) => _bloc.add(FeedReacted(item.target, kind)),
            onReactors: () => unawaited(
              showReactorsSheet(
                context,
                item.target,
                tones: {for (final f in social.friends) f.id: ?f.color},
              ),
            ),
          );
        },
      ),
    );
  }

  /// Opens the task when I have it.
  VoidCallback? _opener(BuildContext context, FeedItem item) {
    final id = item is TaskItem ? item.taskId : null;
    if (id == null) return null;
    final tasks = context.read<TasksBloc>();
    if (!tasks.state.tasks.any((t) => t.id == id)) return null;
    return () {
      final task = tasks.state.tasks.where((t) => t.id == id).firstOrNull;
      if (task != null) showTaskDetail(context, task);
    };
  }

  /// Everything above the cards. What can be absent brings its own gap.
  Widget _top(BuildContext context, FeedState feed, SocialState social) {
    final ready = social.status == SocialStatus.ready;
    final alone = ready && social.friends.isEmpty;
    // One stop each for a screen reader, not one long sentence.
    Widget below(Widget child, {Key? key}) => Padding(
      key: key,
      padding: _gap,
      child: Semantics(container: true, child: child),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Semantics(
          container: true,
          child: _Header(requests: social.requests.length),
        ),
        const SyncStatusPill(),
        for (final r in social.requests)
          below(IncomingRequest(request: r), key: ValueKey('request-${r.id}')),
        _FocusLine(friends: social.friends),
        if (feed.offerSharing &&
            social.friends.isNotEmpty &&
            feed.status == FeedStatus.ready)
          const _ShareHint(),
        if (alone && feed.status != FeedStatus.loading)
          below(const _NoFriends())
        else if (feed.items.isEmpty)
          below(_placeholder(context, feed.status)),
      ],
    );
  }

  Widget _placeholder(BuildContext context, FeedStatus status) {
    final l10n = context.l10n;
    return switch (status) {
      FeedStatus.loading => const Padding(
        padding: EdgeInsets.only(top: AppSpacing.spacing64),
        child: Center(child: KairoLoader()),
      ),
      FeedStatus.offline => const OfflineState(),
      FeedStatus.failure => EmptyState(
        icon: CupertinoIcons.exclamationmark_triangle,
        title: l10n.feedLoadError,
        action: KairoButton(
          label: l10n.tryAgain,
          variant: KairoButtonVariant.tinted,
          onPressed: () => _bloc.add(const FeedRefreshed()),
        ),
      ),
      FeedStatus.ready => KairoCard(
        child: EmptyState(
          icon: CupertinoIcons.sparkles,
          title: l10n.feedEmptyTitle,
          message: l10n.feedEmptyBody,
        ),
      ),
    };
  }
}

class _Header extends StatelessWidget {
  const _Header({required this.requests});

  final int requests;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.spacing4),
      child: Row(
        children: [
          Expanded(
            child: Semantics(
              header: true,
              child: Text(l10n.navFeed, style: context.typography.largeTitle),
            ),
          ),
          KairoRoundButton(
            icon: CupertinoIcons.person_2,
            label: requests == 0
                ? l10n.friends
                : l10n.feedFriendsWaiting(requests),
            dot: requests > 0,
            onPressed: () => context.go('/social/friends'),
          ),
        ],
      ),
    );
  }
}

/// "Leo está en foco · 12 min"; nothing while nobody is.
class _FocusLine extends StatelessWidget {
  const _FocusLine({required this.friends});

  final List<Friend> friends;

  @override
  Widget build(BuildContext context) =>
      BlocBuilder<FriendsFocusCubit, FriendsFocusState>(
        builder: (context, focus) {
          final focusing = focus.focusing;
          final who = [
            for (final f in friends)
              if (focusing.containsKey(f.id)) f,
          ];
          if (who.isEmpty) return const SizedBox.shrink();
          final l10n = context.l10n;
          final colors = context.appColors;
          final first = who.first;
          final name = first.name.split(RegExp(r'\s+')).first;
          return Semantics(
            button: true,
            child: Pressable(
              onPressed: () => context.go('/social/friends'),
              pressedScale: 0.98,
              child: Container(
                margin: _gap,
                constraints: const BoxConstraints(
                  minHeight: AppSpacing.minTouchTarget,
                ),
                padding: const EdgeInsets.symmetric(
                  horizontal: AppSpacing.spacing16,
                  vertical: AppSpacing.spacing8,
                ),
                decoration: BoxDecoration(
                  color: colors.surface,
                  borderRadius: BorderRadius.circular(AppSpacing.radiusTile),
                ),
                child: Row(
                  children: [
                    ExcludeSemantics(
                      child: Icon(
                        CupertinoIcons.timer,
                        size: 18,
                        color: colors.tint,
                      ),
                    ),
                    const SizedBox(width: AppSpacing.spacing8),
                    Expanded(
                      child: Text(
                        who.length == 1
                            ? l10n.feedFocusing(name, focusing[first.id]!)
                            : l10n.feedFocusingMany(who.length - 1, name),
                        style: context.typography.subheadline.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          );
        },
      );
}

/// Once, to whoever shares only how many: they can share which ones too.
class _ShareHint extends StatelessWidget {
  const _ShareHint();

  @override
  Widget build(BuildContext context) => BlocBuilder<ProfileCubit, ProfileState>(
    builder: (context, state) {
      if (state.profile?.activityVisibility != ActivityVisibility.counts) {
        return const SizedBox.shrink();
      }
      final l10n = context.l10n;
      final feed = context.read<FeedBloc>();
      return Padding(
        padding: _gap,
        child: Semantics(
          container: true,
          child: KairoCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(l10n.feedShareTitle, style: context.typography.headline),
                const SizedBox(height: AppSpacing.spacing12),
                OnlineBuilder(
                  builder: (context, online) => KairoButton(
                    label: online ? l10n.feedShareYes : l10n.needsConnection,
                    variant: KairoButtonVariant.tinted,
                    onPressed: online
                        ? () {
                            feed.add(const FeedShareHintAnswered());
                            _openSetting(context);
                          }
                        : null,
                  ),
                ),
                KairoButton(
                  label: l10n.feedShareNo,
                  variant: KairoButtonVariant.plain,
                  onPressed: () => feed.add(const FeedShareHintAnswered()),
                ),
              ],
            ),
          ),
        ),
      );
    },
  );

  static void _openSetting(BuildContext context) {
    final cubit = context.read<ProfileCubit>();
    unawaited(
      showKairoSheet<void>(
        context: context,
        detents: const [KairoSheetDetent.large],
        builder: (context, controller) => BlocProvider.value(
          value: cubit,
          child: ActivityVisibilitySheet(controller: controller),
        ),
      ),
    );
  }
}

class _NoFriends extends StatelessWidget {
  const _NoFriends();

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return KairoCard(
      child: EmptyState(
        icon: CupertinoIcons.person_2,
        title: l10n.noFriendsTitle,
        message: l10n.feedNoFriendsBody,
        action: OnlineBuilder(
          builder: (context, online) => KairoButton(
            label: l10n.addFriend,
            icon: CupertinoIcons.person_add,
            variant: KairoButtonVariant.tinted,
            onPressed: online ? () => openAddFriendSheet(context) : null,
          ),
        ),
      ),
    );
  }
}

/// The next page: on its way, or a retry in its place.
class _End extends StatelessWidget {
  const _End({required this.more});

  final FeedMore more;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: AppSpacing.spacing12),
    child: Center(
      child: more == FeedMore.failed
          ? Column(
              children: [
                Text(
                  context.l10n.feedMoreFailed,
                  style: context.typography.footnote.copyWith(
                    color: context.appColors.labelSecondary,
                  ),
                ),
                KairoButton(
                  label: context.l10n.tryAgain,
                  variant: KairoButtonVariant.plain,
                  onPressed: () =>
                      context.read<FeedBloc>().add(const FeedEndReached()),
                ),
              ],
            )
          : const KairoLoader(),
    ),
  );
}

/// "Hay novedades": it waits at the top until it is tapped.
class _NewsPill extends StatelessWidget {
  const _NewsPill({required this.shown, required this.onTap});

  final bool shown;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    final motion = context.motion;
    // Next to the title when there is room, under it when there is not.
    final scale = MediaQuery.textScalerOf(context).scale(10) / 10;
    final beside = scale <= 1.15 && MediaQuery.sizeOf(context).width >= 375;
    final top = beside
        ? AppSpacing.spacing8
        : AppSpacing.spacing24 + 36 * scale;
    return IgnorePointer(
      ignoring: !shown,
      child: AnimatedSlide(
        offset: Offset(0, shown || motion.reduced ? 0 : -1.5),
        duration: motion.duration(KairoSpring.snappy),
        curve: motion.curve(KairoSpring.snappy),
        child: AnimatedOpacity(
          opacity: shown ? 1 : 0,
          duration: KairoMotion.reducedDuration,
          child: ExcludeSemantics(
            excluding: !shown,
            child: Semantics(
              button: true,
              liveRegion: true,
              child: Pressable(
                onPressed: onTap,
                child: Container(
                  margin: EdgeInsets.only(top: top),
                  constraints: const BoxConstraints(
                    minHeight: AppSpacing.minTouchTarget,
                  ),
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppSpacing.spacing20,
                    vertical: AppSpacing.spacing8,
                  ),
                  decoration: BoxDecoration(
                    color: colors.ink,
                    borderRadius: BorderRadius.circular(AppSpacing.radiusFull),
                    boxShadow: KairoCard.heroShadow,
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      ExcludeSemantics(
                        child: Icon(
                          CupertinoIcons.arrow_up,
                          size: 16,
                          color: colors.lime,
                        ),
                      ),
                      const SizedBox(width: AppSpacing.spacing8),
                      Flexible(
                        child: Text(
                          context.l10n.feedNews,
                          style: context.typography.subheadline.copyWith(
                            color: colors.onInk,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ],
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
