import 'package:flutter/material.dart';

import '../../../../core/extensions/context_extensions.dart';
import '../../../calendar/presentation/widgets/calendar_colors.dart';
import '../../domain/entities/goal.dart';

/// The calendar tone a goal wears.
CalendarTone toneOf(GoalTone tone) => switch (tone) {
  GoalTone.sage => CalendarTone.sage,
  GoalTone.blue => CalendarTone.blue,
  GoalTone.clay => CalendarTone.clay,
  GoalTone.iris => CalendarTone.iris,
  GoalTone.sand => CalendarTone.sand,
};

extension GoalToneColors on BuildContext {
  /// Card fill for [tone] in the current brightness.
  Color goalFill(GoalTone tone) =>
      toneOf(tone).fillFor(Theme.of(this).brightness, appColors.surface);

  /// Text on [goalFill]: the tone's ink in light mode, `label` in dark.
  Color goalInk(GoalTone tone) => Theme.of(this).brightness == Brightness.light
      ? toneOf(tone).ink
      : appColors.label;
}
