import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';

import '../../../../app/theme/app_spacing.dart';
import '../../../../core/extensions/context_extensions.dart';
import '../../../../core/widgets/pressable.dart';
import '../../../tasks/domain/streak.dart';

/// Narrow weekday labels, Monday first.
List<String> mondayFirstNarrowWeekdays(BuildContext context) {
  final sundayFirst = MaterialLocalizations.of(context).narrowWeekdays;
  return [...sundayFirst.skip(1), sundayFirst.first];
}

/// A month of the streak (direction A): each day's number with a dot under
/// it, apricot when earned, pine for a milestone; today on ink. Arrows go
/// back to the first month with an earned day; a tap on an earned day
/// says how many tasks it had.
class StreakMonth extends StatefulWidget {
  const StreakMonth({
    required this.earned,
    required this.milestones,
    required this.counts,
    required this.today,
    super.key,
  });

  final Set<DateTime> earned;
  final Set<DateTime> milestones;
  final Map<DateTime, int> counts;
  final DateTime today;

  @override
  State<StreakMonth> createState() => _StreakMonthState();
}

class _StreakMonthState extends State<StreakMonth> {
  late DateTime _month = DateTime(widget.today.year, widget.today.month);
  DateTime? _picked;

  DateTime get _first {
    if (widget.earned.isEmpty) return _thisMonth;
    final first = widget.earned.reduce((a, b) => a.isBefore(b) ? a : b);
    return DateTime(first.year, first.month);
  }

  DateTime get _thisMonth => DateTime(widget.today.year, widget.today.month);

  bool get _canGoBack => _month.isAfter(_first);
  bool get _canGoForward => _month.isBefore(_thisMonth);

  void _go(int months) => setState(() {
    _month = DateTime(_month.year, _month.month + months);
    _picked = null;
  });

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    final l10n = context.l10n;
    final dates = MaterialLocalizations.of(context);
    final grid = Streak.month(_month.year, _month.month);
    final picked = _picked;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(
              child: Semantics(
                header: true,
                child: Text(
                  dates.formatMonthYear(_month),
                  style: context.typography.headline,
                ),
              ),
            ),
            _Arrow(
              icon: CupertinoIcons.chevron_back,
              label: l10n.streakPreviousMonth,
              onPressed: _canGoBack ? () => _go(-1) : null,
            ),
            const SizedBox(width: AppSpacing.spacing4),
            _Arrow(
              icon: CupertinoIcons.chevron_forward,
              label: l10n.streakNextMonth,
              onPressed: _canGoForward ? () => _go(1) : null,
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.spacing8),
        ExcludeSemantics(
          child: Row(
            children: [
              for (final d in mondayFirstNarrowWeekdays(context))
                Expanded(
                  child: Text(
                    d,
                    textAlign: TextAlign.center,
                    style: context.typography.caption1.copyWith(
                      color: colors.labelSecondary,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(height: AppSpacing.spacing4),
        GridView.count(
          crossAxisCount: 7,
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          childAspectRatio: 0.92,
          padding: EdgeInsets.zero,
          children: [
            for (var i = 0; i < grid.leading; i++) const SizedBox.shrink(),
            for (final day in grid.days) _cell(context, day),
          ],
        ),
        AnimatedSwitcher(
          duration: const Duration(milliseconds: 180),
          child: picked == null
              ? const _Legend(key: ValueKey('legend'))
              : Padding(
                  key: ValueKey(picked),
                  padding: const EdgeInsets.only(top: AppSpacing.spacing8),
                  child: Text(
                    '${dates.formatMediumDate(picked)} · '
                    '${l10n.streakDayDetail(widget.counts[picked] ?? 0)}',
                    style: context.typography.footnote.copyWith(
                      color: colors.labelSecondary,
                    ),
                  ),
                ),
        ),
      ],
    );
  }

  Widget _cell(BuildContext context, DateTime day) {
    final colors = context.appColors;
    final dates = MaterialLocalizations.of(context);
    final earned = widget.earned.contains(day);
    final milestone = widget.milestones.contains(day);
    final today = day == widget.today;
    final count = widget.counts[day] ?? 0;

    final number = Text(
      '${day.day}',
      style: context.typography.footnote.copyWith(
        fontWeight: earned || today ? FontWeight.w800 : FontWeight.w600,
        color: today
            ? colors.onInk
            : earned
            ? colors.label
            : colors.labelSecondary,
        fontFeatures: const [FontFeature.tabularFigures()],
      ),
    );
    final dot = milestone
        ? _Dot(size: 8, color: colors.tint)
        : earned
        ? _Dot(size: 6, color: colors.apricot)
        : const SizedBox(height: 6);

    final cell = Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Container(
          width: 30,
          height: 30,
          alignment: Alignment.center,
          decoration: today
              ? BoxDecoration(color: colors.ink, shape: BoxShape.circle)
              : null,
          child: number,
        ),
        const SizedBox(height: 2),
        dot,
      ],
    );

    return Semantics(
      label: earned
          ? context.l10n.streakDaySemantics(dates.formatMediumDate(day), count)
          : dates.formatMediumDate(day),
      button: earned,
      excludeSemantics: true,
      child: earned
          ? Pressable(
              onPressed: () => setState(() => _picked = day),
              child: cell,
            )
          : cell,
    );
  }
}

class _Dot extends StatelessWidget {
  const _Dot({required this.size, required this.color});

  final double size;
  final Color color;

  @override
  Widget build(BuildContext context) => Container(
    width: size,
    height: size,
    decoration: BoxDecoration(color: color, shape: BoxShape.circle),
  );
}

class _Legend extends StatelessWidget {
  const _Legend({super.key});

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    final style = context.typography.caption1.copyWith(
      color: colors.labelSecondary,
      fontWeight: FontWeight.w600,
    );
    return Padding(
      padding: const EdgeInsets.only(top: AppSpacing.spacing8),
      child: Wrap(
        spacing: AppSpacing.spacing16,
        runSpacing: AppSpacing.spacing4,
        children: [
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              _Dot(size: 6, color: colors.apricot),
              const SizedBox(width: AppSpacing.spacing8),
              Text(context.l10n.streakLegendEarned, style: style),
            ],
          ),
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              _Dot(size: 8, color: colors.tint),
              const SizedBox(width: AppSpacing.spacing8),
              Text(context.l10n.streakLegendMilestone, style: style),
            ],
          ),
        ],
      ),
    );
  }
}

class _Arrow extends StatelessWidget {
  const _Arrow({required this.icon, required this.label, this.onPressed});

  final IconData icon;
  final String label;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    return Semantics(
      button: true,
      enabled: onPressed != null,
      label: label,
      excludeSemantics: true,
      child: Pressable(
        onPressed: onPressed,
        child: Opacity(
          opacity: onPressed == null ? 0.35 : 1,
          child: Container(
            width: AppSpacing.minTouchTarget,
            height: AppSpacing.minTouchTarget,
            decoration: BoxDecoration(
              color: colors.background,
              shape: BoxShape.circle,
            ),
            child: Icon(icon, size: 18, color: colors.labelSecondary),
          ),
        ),
      ),
    );
  }
}
