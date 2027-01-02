import 'dart:math' as math;

import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../../../app/theme/app_spacing.dart';
import '../../../../core/extensions/context_extensions.dart';
import '../../../../core/widgets/pressable.dart';
import '../../../social/presentation/widgets/person_avatar.dart';
import '../../../streak/presentation/widgets/streak_month.dart';
import '../../domain/entities/feed_item.dart';
import '../../domain/entities/person.dart';

/// Who it is, their streak and their week, on `ink`
/// (docs/specs/groups-goals/SPEC-social-profile.md).
class PersonHeader extends StatelessWidget {
  const PersonHeader({
    required this.who,
    required this.action,
    required this.now,
    this.person,
    this.streak,
    this.onBack,
    this.onWho,
    this.onStreak,
    super.key,
  });

  final FeedActor who;

  /// At the end of the first line.
  final Widget action;

  final DateTime now;

  /// Null until it arrives.
  final Person? person;

  /// Mine comes from this phone; otherwise the one of [person].
  final int? streak;

  final VoidCallback? onBack;
  final VoidCallback? onWho;
  final VoidCallback? onStreak;

  static const _sides = EdgeInsets.symmetric(
    horizontal: AppSpacing.screenMargin,
  );

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    final person = this.person;
    final days = streak ?? person?.streak;
    final week = switch (person?.activity) {
      final SharedActivity shared => shared,
      _ => null,
    };
    return Container(
      decoration: BoxDecoration(
        color: colors.ink,
        borderRadius: const BorderRadius.vertical(
          bottom: Radius.circular(AppSpacing.radiusHero),
        ),
      ),
      padding: const EdgeInsets.only(
        top: AppSpacing.spacing8,
        bottom: AppSpacing.spacing24,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            // The icons bring their own space.
            padding: EdgeInsetsDirectional.only(
              start: onBack == null
                  ? AppSpacing.screenMargin
                  : AppSpacing.spacing4,
              end: AppSpacing.spacing4,
            ),
            child: Row(
              children: [
                if (onBack != null)
                  _InkButton(
                    icon: CupertinoIcons.chevron_back,
                    label: MaterialLocalizations.of(context).backButtonTooltip,
                    onPressed: onBack,
                  ),
                Expanded(
                  child: _Who(who: who, onTap: onWho),
                ),
                action,
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.spacing16),
          Padding(
            padding: _sides,
            // Its room is kept, so nothing jumps when it arrives.
            child: Visibility(
              visible: days != null,
              maintainSize: true,
              maintainAnimation: true,
              maintainState: true,
              child: _Totals(
                days: days ?? 0,
                tasks: person?.weekTasks,
                onStreak: onStreak,
              ),
            ),
          ),
          if (week != null) ...[
            const SizedBox(height: AppSpacing.spacing20),
            Padding(
              padding: _sides,
              child: _Bars(
                week: week,
                // My day is this phone's; theirs, the one where they live.
                today: who.isMe
                    ? DateTime(now.year, now.month, now.day)
                    : week.today,
              ),
            ),
          ],
        ],
      ),
    );
  }
}

/// An icon on the header, without a circle.
class _InkButton extends StatelessWidget {
  const _InkButton({
    required this.icon,
    required this.label,
    required this.onPressed,
  });

  final IconData icon;
  final String label;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) => IconButton(
    tooltip: label,
    constraints: const BoxConstraints(
      minWidth: AppSpacing.minTouchTarget,
      minHeight: AppSpacing.minTouchTarget,
    ),
    onPressed: onPressed,
    icon: Icon(icon, size: 22, color: context.appColors.onInk),
  );
}

/// The gear or the three dots of a [PersonHeader].
class PersonHeaderAction extends StatelessWidget {
  const PersonHeaderAction({
    required this.icon,
    required this.label,
    required this.onPressed,
    super.key,
  });

  final IconData icon;
  final String label;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) =>
      _InkButton(icon: icon, label: label, onPressed: onPressed);
}

class _Who extends StatelessWidget {
  const _Who({required this.who, this.onTap});

  final FeedActor who;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    final type = context.typography;
    final username = who.username;
    final row = Row(
      children: [
        ExcludeSemantics(
          child: PersonAvatar(
            id: who.id,
            name: who.name,
            imageUrl: who.avatarUrl,
            color: who.color,
            size: 54,
          ),
        ),
        const SizedBox(width: AppSpacing.spacing12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Semantics(
                header: true,
                child: Text(
                  who.name,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: type.title2.copyWith(color: colors.onInk),
                ),
              ),
              if (username != null && username.isNotEmpty)
                Text(
                  '@$username',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: type.footnote.copyWith(color: colors.onInkSecondary),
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
        hint: context.l10n.editProfile,
        child: Pressable(onPressed: onTap, pressedScale: 0.98, child: row),
      ),
    );
  }
}

/// The streak in large, and the week's tasks at its side, or under it with
/// large text.
class _Totals extends StatelessWidget {
  const _Totals({required this.days, required this.tasks, this.onStreak});

  final int days;
  final int? tasks;
  final VoidCallback? onStreak;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final colors = context.appColors;
    final type = context.typography;
    final tasks = this.tasks;
    final number = Row(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.baseline,
      textBaseline: TextBaseline.alphabetic,
      children: [
        Text(
          '$days',
          textScaler: MediaQuery.textScalerOf(context)
              .clamp(maxScaleFactor: 1.3),
          style: type.largeTitle.copyWith(
            fontSize: 64,
            height: 1,
            color: colors.lime,
          ),
        ),
        const SizedBox(width: AppSpacing.spacing8),
        Flexible(
          child: Text(
            l10n.streakDaysInARow(days),
            style: type.headline.copyWith(color: colors.onInk),
          ),
        ),
      ],
    );
    final streak = MergeSemantics(
      child: onStreak == null
          ? number
          : Semantics(
              button: true,
              hint: l10n.streakOpen,
              child: Pressable(
                onPressed: onStreak,
                pressedScale: 0.98,
                child: number,
              ),
            ),
    );
    final large = MediaQuery.textScalerOf(context).scale(10) >= 15;
    final week = tasks == null
        ? null
        : Text(
            l10n.personWeekTasks(tasks),
            textAlign: large ? TextAlign.start : TextAlign.end,
            style: type.subheadline.copyWith(color: colors.onInkSecondary),
          );
    if (large) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [streak, ?week],
      );
    }
    return Row(
      crossAxisAlignment: CrossAxisAlignment.baseline,
      textBaseline: TextBaseline.alphabetic,
      children: [
        // Its own width, so the week's total stays on one line.
        ConstrainedBox(
          constraints: BoxConstraints(
            maxWidth: MediaQuery.sizeOf(context).width * 0.62,
          ),
          child: streak,
        ),
        if (week != null) ...[
          const SizedBox(width: AppSpacing.spacing12),
          Expanded(child: week),
        ],
      ],
    );
  }
}

/// A bar for each day, today in lime.
class _Bars extends StatelessWidget {
  const _Bars({required this.week, required this.today});

  final SharedActivity week;
  final DateTime today;

  static const _low = 8.0;
  static const _high = 66.0;

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    final letters = mondayFirstNarrowWeekdays(context);
    final names = DateFormat.EEEE(context.l10n.localeName);
    final most = week.week.fold(1, (most, d) => math.max(most, d.tasks));
    return Row(
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        for (final (i, d) in week.week.indexed) ...[
          if (i > 0) const SizedBox(width: AppSpacing.spacing8),
          Expanded(
            child: Semantics(
              container: true,
              // Nothing to say of a day to come.
              label: d.day.isAfter(today)
                  ? null
                  : context.l10n.personDay(d.tasks, names.format(d.day)),
              excludeSemantics: true,
              child: Column(
                children: [
                  Container(
                    height: _low + (_high - _low) * d.tasks / most,
                    decoration: BoxDecoration(
                      color: d.day == today
                          ? colors.lime
                          : Color.alphaBlend(
                              colors.onInk.withValues(alpha: 0.24),
                              colors.ink,
                            ),
                      borderRadius: BorderRadius.circular(
                        AppSpacing.radiusSmall,
                      ),
                    ),
                  ),
                  const SizedBox(height: AppSpacing.spacing4),
                  Text(
                    letters[i % letters.length],
                    textScaler: MediaQuery.textScalerOf(context)
                        .clamp(maxScaleFactor: 1.5),
                    style: context.typography.caption1.copyWith(
                      color: colors.onInkSecondary,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ],
    );
  }
}
