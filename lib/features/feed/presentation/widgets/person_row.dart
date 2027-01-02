import 'package:flutter/cupertino.dart';

import '../../../../app/theme/app_spacing.dart';
import '../../../../core/extensions/context_extensions.dart';
import '../../../../core/widgets/pressable.dart';
import '../../../photos/presentation/widgets/task_photo_image.dart';
import '../../domain/entities/feed_item.dart';
import '../feed_time.dart';
import 'feed_photo.dart';
import 'reaction_bar.dart';
import 'reaction_face.dart';

/// One achievement in a profile, in short; a tap opens its card.
class PersonRow extends StatelessWidget {
  const PersonRow({
    required this.item,
    required this.now,
    required this.onTap,
    this.unseen = false,
    this.first = false,
    this.last = false,
    super.key,
  });

  final FeedItem item;
  final DateTime now;
  final VoidCallback onTap;

  /// Mine, and my friends do not get it.
  final bool unseen;

  /// Where it stands in its group, for the corners.
  final bool first;
  final bool last;

  static const _leading = 36.0;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final colors = context.appColors;
    final type = context.typography;
    final when = feedTime(l10n, item, now);
    final (title, detail) = switch (item) {
      final TaskItem task => (task.title, task.goalTitle),
      final GoalItem goal => (
        goal.title,
        goal.actor.isMe ? l10n.feedGoalDoneMe : l10n.feedGoalDone,
      ),
      final StreakItem streak => (
        streak.actor.isMe
            ? l10n.feedStreakMe(streak.days)
            : l10n.feedStreak(streak.actor.firstName, streak.days),
        null,
      ),
      final DayItem day => (
        '${feedDayNumber(day)} ${feedDayText(l10n, day)}',
        null,
      ),
    };
    const corner = Radius.circular(AppSpacing.radiusTile);
    final faces = item.reactions.shown;

    final row = Padding(
      padding: const EdgeInsets.symmetric(vertical: 10),
      child: Row(
        children: [
          ExcludeSemantics(child: _Mark(item: item)),
          const SizedBox(width: AppSpacing.spacing12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: type.headline),
                Text(
                  detail == null ? when : '$detail · $when',
                  style: type.footnote.copyWith(color: colors.labelSecondary),
                ),
              ],
            ),
          ),
          if (faces.isNotEmpty)
            Padding(
              padding: const EdgeInsetsDirectional.only(
                start: AppSpacing.spacing8,
              ),
              child: Semantics(
                label: l10n.reactLineLabel(reactionLine(l10n, item.reactions)),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    for (final (i, kind) in faces.indexed)
                      Align(
                        widthFactor: i == faces.length - 1 ? 1 : 0.7,
                        child: ReactionFace(kind, size: 22),
                      ),
                  ],
                ),
              ),
            ),
          if (unseen)
            Padding(
              padding: const EdgeInsetsDirectional.only(
                start: AppSpacing.spacing8,
              ),
              child: Icon(
                CupertinoIcons.eye_slash,
                size: 18,
                color: colors.labelSecondary,
                semanticLabel: l10n.personUnseen,
              ),
            ),
        ],
      ),
    );

    return DecoratedBox(
      decoration: BoxDecoration(
        color: colors.surface,
        borderRadius: BorderRadius.vertical(
          top: first ? corner : Radius.zero,
          bottom: last ? corner : Radius.zero,
        ),
      ),
      child: Column(
        children: [
          MergeSemantics(
            child: Semantics(
              button: true,
              child: Pressable(
                onPressed: onTap,
                pressedScale: 0.98,
                child: Container(
                  constraints: const BoxConstraints(minHeight: 62),
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppSpacing.spacing16,
                  ),
                  alignment: AlignmentDirectional.centerStart,
                  child: row,
                ),
              ),
            ),
          ),
          if (!last)
            Container(
              height: AppSpacing.hairline,
              margin: const EdgeInsetsDirectional.only(
                start: AppSpacing.spacing16 + _leading + AppSpacing.spacing12,
              ),
              color: colors.separator,
            ),
        ],
      ),
    );
  }
}

/// Its photo, or what it is.
class _Mark extends StatelessWidget {
  const _Mark({required this.item});

  final FeedItem item;

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    if (item case TaskItem(:final photo?)) {
      return ClipRRect(
        borderRadius: BorderRadius.circular(AppSpacing.radiusMedium),
        child: SizedBox.square(
          dimension: PersonRow._leading,
          child: TaskPhotoImage(photo: shownPhoto(context, photo)),
        ),
      );
    }
    final (icon, ground, color) = switch (item) {
      GoalItem() => (CupertinoIcons.flag_fill, colors.tintSoft, colors.tint),
      StreakItem() => (CupertinoIcons.flame_fill, colors.ink, colors.lime),
      _ => (CupertinoIcons.checkmark_alt, colors.tintSoft, colors.tint),
    };
    return Container(
      width: PersonRow._leading,
      height: PersonRow._leading,
      decoration: BoxDecoration(color: ground, shape: BoxShape.circle),
      child: Icon(icon, size: 18, color: color),
    );
  }
}
