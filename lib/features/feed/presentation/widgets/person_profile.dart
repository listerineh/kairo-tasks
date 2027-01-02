import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../app/theme/app_spacing.dart';
import '../../../../core/extensions/context_extensions.dart';
import '../../../../core/widgets/empty_state.dart';
import '../../../../core/widgets/kairo_button.dart';
import '../../../../core/widgets/kairo_card.dart';
import '../../../../core/widgets/kairo_loader.dart';
import '../../../../core/widgets/kairo_tab_bar.dart';
import '../../../../core/widgets/offline_state.dart';
import '../../../dashboard/domain/mascot/mascot_mood.dart';
import '../../../dashboard/presentation/widgets/mascot/kairo_mascot.dart';
import '../../../tasks/presentation/widgets/task_feedback.dart';
import '../../domain/entities/feed_item.dart';
import '../../domain/entities/person.dart';
import '../bloc/feed_bloc.dart' show FeedMore;
import '../bloc/person_bloc.dart';
import 'feed_end.dart';
import 'feed_photo.dart';
import 'person_card_sheet.dart';
import 'person_header.dart';
import 'person_row.dart';

/// Reads the profile of [id] each time it comes to the front.
class PersonOpener extends StatefulWidget {
  const PersonOpener({required this.id, required this.child, super.key});

  final String id;
  final Widget child;

  @override
  State<PersonOpener> createState() => _PersonOpenerState();
}

class _PersonOpenerState extends State<PersonOpener> {
  bool _onScreen = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // Off in a hidden tab and under another page.
    final onScreen = TickerMode.valuesOf(context).enabled;
    if (onScreen && !_onScreen) _open();
    _onScreen = onScreen;
  }

  @override
  void didUpdateWidget(PersonOpener old) {
    super.didUpdateWidget(old);
    if (old.id != widget.id) _open();
  }

  void _open() => context.read<PersonBloc>().add(PersonOpened(widget.id));

  @override
  Widget build(BuildContext context) => widget.child;
}

/// Someone's profile, or mine: who, their streak and week, photos and
/// activity (docs/specs/groups-goals/SPEC-social-profile.md).
class PersonProfile extends StatefulWidget {
  const PersonProfile({
    required this.who,
    required this.action,
    required this.onPhotos,
    this.streak,
    this.onBack,
    this.onWho,
    this.onStreak,
    this.onRefresh,
    this.between = const [],
    this.underActivity,
    this.tones = const {},
    this.now,
    super.key,
  });

  final FeedActor who;

  /// At the end of the header.
  final Widget action;

  /// Opens all their photos.
  final VoidCallback onPhotos;

  /// Mine, from this phone.
  final int? streak;
  final VoidCallback? onBack;
  final VoidCallback? onWho;
  final VoidCallback? onStreak;

  /// What else to read again on a pull.
  final VoidCallback? onRefresh;

  /// Between the header and the photos.
  final List<Widget> between;

  /// Under the title "Actividad".
  final Widget? underActivity;

  /// The colors I gave my friends, by id.
  final Map<String, String> tones;

  /// Fixed in goldens; otherwise the current time.
  final DateTime? now;

  @override
  State<PersonProfile> createState() => _PersonProfileState();
}

class _PersonProfileState extends State<PersonProfile> {
  final _scroll = ScrollController();
  final _header = GlobalKey();

  /// Its last height; it is not there while it is scrolled away.
  double _headerHeight = double.infinity;

  static const _endMargin = 800.0;

  PersonBloc get _bloc => context.read<PersonBloc>();

  @override
  void initState() {
    super.initState();
    _scroll.addListener(_onScroll);
  }

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  void _onScroll() {
    _headerHeight = _header.currentContext?.size?.height ?? _headerHeight;
    final state = _bloc.state;
    if (state.next == null || state.more != FeedMore.idle) return;
    if (_scroll.position.extentAfter < _endMargin) {
      _bloc.add(const PersonEndReached());
    }
  }

  Future<void> _refresh() {
    final done = Completer<void>();
    _bloc.add(PersonRefreshed(done));
    widget.onRefresh?.call();
    return done.future;
  }

  @override
  Widget build(BuildContext context) => TaskFeedbackListener(
    child: BlocListener<PersonBloc, PersonState>(
      // A first page shorter than the screen never scrolls.
      listenWhen: (a, b) => a.items != b.items,
      listener: (_, _) => WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && _scroll.hasClients) _onScroll();
      }),
      child: Scaffold(
        backgroundColor: context.appColors.background,
        body: DefaultTextStyle.merge(
          style: TextStyle(color: context.appColors.label),
          child: Stack(
            children: [
              Column(
                children: [
                  _StatusBar(
                    scroll: _scroll,
                    headerHeight: () => _headerHeight,
                  ),
                  Expanded(
                    child: Stack(
                      children: [
                        _Overscroll(scroll: _scroll),
                        BlocBuilder<PersonBloc, PersonState>(builder: _list),
                      ],
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    ),
  );

  Widget _list(BuildContext context, PersonState state) {
    final items = state.items;
    final now = widget.now ?? DateTime.now();
    return RefreshIndicator.adaptive(
      onRefresh: _refresh,
      child: ListView.builder(
        controller: _scroll,
        physics: const AlwaysScrollableScrollPhysics(),
        padding: EdgeInsets.only(
          bottom: math.max(
            MediaQuery.paddingOf(context).bottom,
            KairoTabBar.contentPadding(context),
          ),
        ),
        itemCount: 1 + items.length + (state.next == null ? 0 : 1),
        itemBuilder: (context, i) {
          if (i == 0) return _top(context, state);
          final index = i - 1;
          if (index == items.length) {
            return FeedEnd(
              more: state.more,
              onRetry: () => _bloc.add(const PersonEndReached()),
            );
          }
          final item = items[index];
          return Padding(
            key: ValueKey(item.id),
            padding: const EdgeInsets.symmetric(
              horizontal: AppSpacing.screenMargin,
            ),
            child: PersonRow(
              item: item,
              now: now,
              unseen: state.unseen.contains(item.id),
              first: index == 0,
              last: index == items.length - 1,
              onTap: () => showPersonCard(
                context,
                item,
                now: widget.now,
                tones: widget.tones,
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _top(BuildContext context, PersonState state) {
    final person = state.person;
    final shared = switch (person?.activity) {
      final SharedActivity shared => shared,
      _ => null,
    };
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        PersonHeader(
          key: _header,
          who: widget.who,
          action: widget.action,
          now: widget.now ?? DateTime.now(),
          person: person,
          streak: widget.streak,
          onBack: widget.onBack,
          onWho: widget.onWho,
          onStreak: widget.onStreak,
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.screenMargin,
            AppSpacing.spacing16,
            AppSpacing.screenMargin,
            0,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              ...widget.between,
              if (shared != null && shared.lastPhotos.isNotEmpty)
                _Photos(shared: shared, onAll: widget.onPhotos),
              if (person?.activity is TotalsOnly)
                _SharesNothing(who: widget.who)
              else ...[
                _Title(context.l10n.personActivity),
                ?widget.underActivity,
                if (state.items.isEmpty) _placeholder(context, state.status),
              ],
            ],
          ),
        ),
      ],
    );
  }

  Widget _placeholder(BuildContext context, PersonStatus status) {
    final l10n = context.l10n;
    return switch (status) {
      PersonStatus.loading => const Padding(
        padding: EdgeInsets.only(top: AppSpacing.spacing32),
        child: Center(child: KairoLoader()),
      ),
      PersonStatus.offline => const OfflineState(),
      PersonStatus.failure || PersonStatus.gone => EmptyState(
        icon: CupertinoIcons.exclamationmark_triangle,
        title: l10n.personLoadError,
        action: KairoButton(
          label: l10n.tryAgain,
          variant: KairoButtonVariant.tinted,
          onPressed: () => _bloc.add(const PersonRefreshed()),
        ),
      ),
      PersonStatus.ready => KairoCard(
        child: EmptyState(
          icon: CupertinoIcons.sparkles,
          title: l10n.personEmptyTitle,
          message: widget.who.isMe ? l10n.personEmptyMe : null,
        ),
      ),
    };
  }
}

/// The ground under the clock: the header's while it is there.
class _StatusBar extends StatelessWidget {
  const _StatusBar({required this.scroll, required this.headerHeight});

  final ScrollController scroll;
  final double Function() headerHeight;

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    final height = MediaQuery.paddingOf(context).top;
    return ListenableBuilder(
      listenable: scroll,
      builder: (context, _) {
        final onInk =
            !scroll.hasClients ||
            scroll.offset < headerHeight() - AppSpacing.radiusHero;
        return AnnotatedRegion<SystemUiOverlayStyle>(
          value: onInk || context.isDarkMode
              ? SystemUiOverlayStyle.light
              : SystemUiOverlayStyle.dark,
          child: Container(
            height: height,
            color: onInk ? colors.ink : colors.background,
          ),
        );
      },
    );
  }
}

/// Keeps the header joined to the top while the list is pulled down.
class _Overscroll extends StatelessWidget {
  const _Overscroll({required this.scroll});

  final ScrollController scroll;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: scroll,
    builder: (context, _) {
      final pulled = scroll.hasClients ? -scroll.offset : 0.0;
      return Container(
        height: pulled > 0 ? pulled + AppSpacing.radiusHero : 0,
        color: context.appColors.ink,
      );
    },
  );
}

class _Title extends StatelessWidget {
  const _Title(this.text, {this.action});

  final String text;
  final Widget? action;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(horizontal: AppSpacing.spacing4),
    child: ConstrainedBox(
      constraints: const BoxConstraints(minHeight: AppSpacing.minTouchTarget),
      child: Row(
        children: [
          Expanded(
            child: Semantics(
              header: true,
              child: Text(text, style: context.typography.title2),
            ),
          ),
          ?action,
        ],
      ),
    ),
  );
}

/// The last three, and the way to the rest.
class _Photos extends StatelessWidget {
  const _Photos({required this.shared, required this.onAll});

  final SharedActivity shared;
  final VoidCallback onAll;

  static const _shown = 3;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final photos = shared.lastPhotos.take(_shown).toList();
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.spacing16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _Title(
            l10n.personPhotos,
            action: shared.photos <= _shown
                ? null
                : Semantics(
                    container: true,
                    button: true,
                    label: l10n.personPhotosAllLabel(shared.photos),
                    excludeSemantics: true,
                    onTap: onAll,
                    child: KairoButton(
                      label: l10n.personPhotosAll(shared.photos),
                      variant: KairoButtonVariant.plain,
                      onPressed: onAll,
                    ),
                  ),
          ),
          Row(
            children: [
              for (var i = 0; i < _shown; i++) ...[
                if (i > 0) const SizedBox(width: AppSpacing.spacing8),
                Expanded(
                  child: i < photos.length
                      ? AspectRatio(
                          aspectRatio: 1,
                          child: FeedPhoto(
                            photo: photos[i].photo!,
                            title: photos[i].title,
                          ),
                        )
                      : const SizedBox.shrink(),
                ),
              ],
            ],
          ),
        ],
      ),
    );
  }
}

class _SharesNothing extends StatelessWidget {
  const _SharesNothing({required this.who});

  final FeedActor who;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return KairoCard(
      child: Row(
        children: [
          const ExcludeSemantics(
            child: IgnorePointer(
              child: KairoMascot(
                mood: MascotMood.sleeping,
                progress: 0,
                size: 84,
              ),
            ),
          ),
          const SizedBox(width: AppSpacing.spacing12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  l10n.personNone(who.firstName),
                  style: context.typography.headline,
                ),
                Text(
                  l10n.personNoneBody,
                  style: context.typography.footnote.copyWith(
                    color: context.appColors.labelSecondary,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
