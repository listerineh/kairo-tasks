import 'package:flutter/cupertino.dart';

import '../../../../app/theme/app_spacing.dart';
import '../../../../core/extensions/context_extensions.dart';
import '../../../../core/widgets/kairo_card.dart';
import '../../../../core/widgets/pressable.dart';
import '../../../dashboard/domain/mascot/mascot_mood.dart';
import '../../../dashboard/presentation/widgets/mascot/kairo_mascot.dart';
import '../../../photos/domain/entities/task_photo.dart';
import '../../../photos/presentation/widgets/photo_viewer.dart';
import '../../../photos/presentation/widgets/task_photo_image.dart';
import '../../../photos/presentation/widgets/task_photo_thumb.dart';
import '../../../safety/presentation/widgets/person_safety.dart';
import '../../../social/presentation/widgets/person_avatar.dart';
import '../../domain/entities/feed_item.dart';
import '../../domain/entities/reaction.dart';
import '../feed_time.dart';
import 'reaction_bar.dart';

/// One achievement in the Muro ("Tarjetas",
/// docs/specs/groups-goals/SPEC-feed.md): who and when, then what.
class FeedCard extends StatelessWidget {
  const FeedCard({
    required this.item,
    required this.now,
    this.color,
    this.onPerson,
    this.onOpen,
    this.onReact,
    this.onReactors,
    super.key,
  });

  final FeedItem item;
  final DateTime now;

  /// The color I gave this friend; otherwise their own.
  final String? color;

  /// Opens the person; null for me.
  final VoidCallback? onPerson;

  /// Opens the task, when I can.
  final VoidCallback? onOpen;

  /// Changes my reaction; null takes it back. Nobody reacts to their own.
  final ValueChanged<ReactionKind?>? onReact;

  /// Opens who reacted.
  final VoidCallback? onReactors;

  /// Nothing under a card of mine that nobody reacted to.
  Widget? _reactions({bool onInk = false}) {
    final react = item.actor.isMe ? null : onReact;
    if (react == null && item.reactions.isEmpty) return null;
    return ReactionBar(
      reactions: item.reactions,
      onReact: react,
      onReactors: onReactors,
      onInk: onInk,
    );
  }

  @override
  Widget build(BuildContext context) => switch (item) {
    final StreakItem streak => _StreakCard(card: this, item: streak),
    final TaskItem task => KairoCard(
      child: _Body(
        card: this,
        children: [
          _Achievement(
            title: task.title,
            subtitle: task.goalTitle == null
                ? null
                : context.l10n.feedGoalOf(task.goalTitle!),
            onTap: onOpen,
          ),
          if (task.photo case final photo?)
            _Photo(photo: photo, title: task.title),
        ],
      ),
    ),
    final GoalItem goal => KairoCard(
      child: _Body(
        card: this,
        children: [
          Row(
            children: [
              Expanded(
                child: _Achievement(
                  title: goal.title,
                  subtitle: goal.actor.isMe
                      ? context.l10n.feedGoalDoneMe
                      : context.l10n.feedGoalDone,
                ),
              ),
              const ExcludeSemantics(
                child: KairoMascot(
                  mood: MascotMood.happy,
                  progress: 1,
                  size: 84,
                ),
              ),
            ],
          ),
        ],
      ),
    ),
    final DayItem day => KairoCard(
      child: _Body(
        card: this,
        children: [_Count(item: day)],
      ),
    ),
  };
}

/// Who, when, the three dots, and [children] under them.
class _Body extends StatelessWidget {
  const _Body({required this.card, required this.children});

  final FeedCard card;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      _Who(card: card),
      for (final child in [...children, ?card._reactions()]) ...[
        const SizedBox(height: AppSpacing.spacing12),
        child,
      ],
    ],
  );
}

class _Who extends StatelessWidget {
  const _Who({required this.card});

  final FeedCard card;

  @override
  Widget build(BuildContext context) {
    final type = context.typography;
    final actor = card.item.actor;
    final name = actor.isMe ? context.l10n.feedYou : actor.name;
    final who = Row(
      children: [
        _Avatar(card: card),
        const SizedBox(width: AppSpacing.spacing12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(name, style: type.headline),
              Text(
                feedTime(context.l10n, card.item, card.now),
                style: type.footnote.copyWith(
                  color: context.appColors.labelSecondary,
                ),
              ),
            ],
          ),
        ),
      ],
    );
    return Row(
      children: [
        Expanded(
          child: card.onPerson == null
              ? MergeSemantics(child: who)
              : MergeSemantics(
                  child: Semantics(
                    button: true,
                    child: Pressable(
                      onPressed: card.onPerson,
                      pressedScale: 0.98,
                      child: who,
                    ),
                  ),
                ),
        ),
        _Dots(item: card.item),
      ],
    );
  }
}

class _Avatar extends StatelessWidget {
  const _Avatar({required this.card});

  final FeedCard card;

  @override
  Widget build(BuildContext context) {
    final actor = card.item.actor;
    return ExcludeSemantics(
      child: PersonAvatar(
        id: actor.id,
        name: actor.name,
        imageUrl: actor.avatarUrl,
        color: card.color ?? actor.color,
      ),
    );
  }
}

/// Report or block, on what someone else did.
class _Dots extends StatelessWidget {
  const _Dots({required this.item, this.color});

  final FeedItem item;
  final Color? color;

  @override
  Widget build(BuildContext context) => item.actor.isMe
      ? const SizedBox.shrink()
      : PersonSafetyButton(
          userId: item.actor.id,
          name: item.actor.name,
          // Only a number: there is nothing in it to report but its person.
          activityId: item is DayItem ? null : item.id,
          color: color,
        );
}

/// A checked circle with what was done.
class _Achievement extends StatelessWidget {
  const _Achievement({required this.title, this.subtitle, this.onTap});

  final String title;
  final String? subtitle;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    final type = context.typography;
    final row = Row(
      children: [
        ExcludeSemantics(
          child: Container(
            width: 26,
            height: 26,
            decoration: BoxDecoration(
              color: colors.tint,
              shape: BoxShape.circle,
            ),
            child: Icon(
              CupertinoIcons.checkmark_alt,
              size: 17,
              color: colors.surface,
            ),
          ),
        ),
        const SizedBox(width: AppSpacing.spacing12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(title, style: type.headline),
              if (subtitle case final text?)
                Text(
                  text,
                  style: type.footnote.copyWith(color: colors.labelSecondary),
                ),
            ],
          ),
        ),
      ],
    );
    if (onTap == null) return MergeSemantics(child: row);
    return MergeSemantics(
      child: Semantics(
        button: true,
        child: Pressable(
          onPressed: onTap,
          pressedScale: 0.98,
          child: ConstrainedBox(
            constraints: const BoxConstraints(
              minHeight: AppSpacing.minTouchTarget,
            ),
            child: row,
          ),
        ),
      ),
    );
  }
}

class _Photo extends StatelessWidget {
  const _Photo({required this.photo, required this.title});

  final TaskPhoto photo;
  final String title;

  @override
  Widget build(BuildContext context) {
    // Mine is on this phone already.
    final own = maybePhotosCubit(context)?.state.photoFor(photo.taskId);
    final shown = own != null && own.path == photo.path ? own : photo;
    return Semantics(
      container: true,
      button: true,
      image: true,
      label: context.l10n.photoOf(title),
      excludeSemantics: true,
      child: Pressable(
        onPressed: () => showPhotoViewer(context, shown, title),
        pressedScale: 0.98,
        child: ClipRRect(
          borderRadius: BorderRadius.circular(AppSpacing.radiusLarge),
          child: AspectRatio(
            aspectRatio: 16 / 9,
            child: TaskPhotoImage(photo: shown, thumb: false),
          ),
        ),
      ),
    );
  }
}

/// "5 tareas completadas", in large, without saying which.
class _Count extends StatelessWidget {
  const _Count({required this.item});

  final DayItem item;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final colors = context.appColors;
    final type = context.typography;
    final onlyGoals = item.tasks == 0;
    final number = onlyGoals ? item.goals : item.tasks;
    final what = [
      if (onlyGoals) l10n.feedDayGoals(number) else l10n.feedDayTasks(number),
      if (!onlyGoals && item.goals > 0) l10n.feedDayAlsoGoals(item.goals),
    ].join(' ');
    return MergeSemantics(
      child: Row(
        children: [
          Text(
            '$number',
            style: type.largeTitle.copyWith(
              fontSize: 44,
              height: 1.05,
              color: colors.tint,
            ),
          ),
          const SizedBox(width: AppSpacing.spacing12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(what, style: type.headline),
                Text(
                  item.actor.isMe ? l10n.feedOnlyCountMe : l10n.feedOnlyCount,
                  style: type.footnote.copyWith(color: colors.labelSecondary),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// A milestone on `ink`, with its number in lime.
class _StreakCard extends StatelessWidget {
  const _StreakCard({required this.card, required this.item});

  final FeedCard card;
  final StreakItem item;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final colors = context.appColors;
    final type = context.typography;
    final text = Row(
      children: [
        _Avatar(card: card),
        const SizedBox(width: AppSpacing.spacing12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                item.actor.isMe
                    ? l10n.feedStreakMe(item.days)
                    : l10n.feedStreak(item.actor.firstName, item.days),
                style: type.headline.copyWith(color: colors.onInk),
              ),
              Text(
                l10n.feedStreakLabel(feedTime(l10n, item, card.now)),
                style: type.footnote.copyWith(color: colors.onInkSecondary),
              ),
            ],
          ),
        ),
        const SizedBox(width: AppSpacing.spacing8),
        // The sentence already says it.
        ExcludeSemantics(
          child: Text(
            '${item.days}',
            textScaler: MediaQuery.textScalerOf(context)
                .clamp(maxScaleFactor: 1.3),
            style: type.largeTitle.copyWith(color: colors.lime),
          ),
        ),
      ],
    );
    return KairoCard(
      style: KairoCardStyle.ink,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: MergeSemantics(
                  child: card.onPerson == null
                      ? text
                      : Semantics(
                          button: true,
                          child: Pressable(
                            onPressed: card.onPerson,
                            pressedScale: 0.98,
                            child: text,
                          ),
                        ),
                ),
              ),
              _Dots(item: item, color: colors.onInkSecondary),
            ],
          ),
          if (card._reactions(onInk: true) case final reactions?) ...[
            const SizedBox(height: AppSpacing.spacing12),
            reactions,
          ],
        ],
      ),
    );
  }
}
