import 'dart:async';

import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../app/theme/app_spacing.dart';
import '../../../../core/extensions/context_extensions.dart';
import '../../../../core/widgets/grouped_section.dart';
import '../../../../core/widgets/kairo_large_title_scaffold.dart';
import '../../../../core/widgets/kairo_sheet.dart';
import '../../domain/entities/notification_settings.dart';
import '../../domain/notification_type.dart';
import '../cubit/notification_settings_cubit.dart';
import '../notification_copy.dart';

/// Yo › Notificaciones: one row per topic, quiet hours and privacy.
class NotificationSettingsPage extends StatefulWidget {
  const NotificationSettingsPage({super.key});

  @override
  State<NotificationSettingsPage> createState() =>
      _NotificationSettingsPageState();
}

class _NotificationSettingsPageState extends State<NotificationSettingsPage> {
  late final AppLifecycleListener _lifecycle;

  @override
  void initState() {
    super.initState();
    // Back from the phone's settings, the permission may have changed.
    _lifecycle = AppLifecycleListener(
      onResume: () => unawaited(
        context.read<NotificationSettingsCubit>().checkPermission(),
      ),
    );
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return BlocBuilder<NotificationSettingsCubit, NotificationSettingsState>(
      builder: (context, state) {
        final cubit = context.read<NotificationSettingsCubit>();
        final s = state.settings;

        GroupedRow topic(
          NotificationCategory category,
          IconData icon,
          String title,
          String subtitle,
        ) => GroupedRow(
          leading: Icon(icon),
          title: title,
          subtitle: subtitle,
          trailing: Text(notificationLevelLabel(l10n, s.levelOf(category))),
          showChevron: true,
          onTap: () => _openTopic(context, category, title),
        );

        return KairoLargeTitleScaffold(
          title: l10n.notifications,
          slivers: [
            SliverList.list(
              children: [
                if (!state.allowed) ...[
                  GroupedSection(
                    footer: l10n.notifBlockedHint,
                    children: [
                      GroupedRow(
                        leading: const Icon(CupertinoIcons.bell_slash),
                        title: l10n.notifBlocked,
                        showChevron: true,
                        onTap: () => unawaited(cubit.askPermission()),
                      ),
                    ],
                  ),
                  const SizedBox(height: AppSpacing.spacing24),
                ],
                GroupedSection(
                  header: l10n.notifTopics,
                  children: [
                    topic(
                      NotificationCategory.tasks,
                      CupertinoIcons.checkmark_circle,
                      l10n.notifCategoryTasks,
                      l10n.notifCategoryTasksHint,
                    ),
                    topic(
                      NotificationCategory.social,
                      CupertinoIcons.person_2,
                      l10n.notifCategorySocial,
                      l10n.notifCategorySocialHint,
                    ),
                    topic(
                      NotificationCategory.streak,
                      CupertinoIcons.flame,
                      l10n.notifCategoryStreak,
                      l10n.notifCategoryStreakHint,
                    ),
                    topic(
                      NotificationCategory.focus,
                      CupertinoIcons.timer,
                      l10n.notifCategoryFocus,
                      l10n.notifCategoryFocusHint,
                    ),
                  ],
                ),
                const SizedBox(height: AppSpacing.spacing24),
                GroupedSection(
                  header: l10n.notifRest,
                  footer: l10n.notifQuietFooter,
                  children: [
                    GroupedRow(
                      leading: const Icon(CupertinoIcons.moon),
                      title: l10n.notifQuiet,
                      subtitle: l10n.notifQuietHint,
                      trailing: _Toggle(
                        label: l10n.notifQuiet,
                        value: s.quietHours,
                        onChanged: (v) => unawaited(cubit.setQuietHours(on: v)),
                      ),
                    ),
                    if (s.quietHours)
                      GroupedRow(
                        leading: const Icon(CupertinoIcons.clock),
                        title: l10n.notifQuietRange(
                          _time(context, s.quietStart),
                          _time(context, s.quietEnd),
                        ),
                        trailing: Text(l10n.notifChange),
                        showChevron: true,
                        onTap: () => _openQuiet(context),
                      ),
                  ],
                ),
                const SizedBox(height: AppSpacing.spacing24),
                GroupedSection(
                  header: l10n.notifPrivacy,
                  children: [
                    GroupedRow(
                      leading: const Icon(CupertinoIcons.eye_slash),
                      title: l10n.notifHide,
                      subtitle: l10n.notifHideHint,
                      trailing: _Toggle(
                        label: l10n.notifHide,
                        value: s.hideContent,
                        onChanged: (v) =>
                            unawaited(cubit.setHideContent(on: v)),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ],
        );
      },
    );
  }

  static String _time(BuildContext context, DayMinute m) =>
      TimeOfDay(hour: m.hour, minute: m.minute).format(context);

  static void _openSheet(BuildContext context, Widget child) {
    final cubit = context.read<NotificationSettingsCubit>();
    unawaited(
      showKairoSheet<void>(
        context: context,
        builder: (context, controller) => BlocProvider.value(
          value: cubit,
          child: ListView(
            controller: controller,
            padding: const EdgeInsets.only(
              top: AppSpacing.spacing8,
              bottom: AppSpacing.spacing32,
            ),
            children: [child],
          ),
        ),
      ),
    );
  }

  static void _openTopic(
    BuildContext context,
    NotificationCategory category,
    String title,
  ) => _openSheet(context, TopicOptions(category: category, title: title));

  static void _openQuiet(BuildContext context) =>
      _openSheet(context, const QuietHoursOptions());
}

class _SheetTitle extends StatelessWidget {
  const _SheetTitle(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(
      AppSpacing.screenMargin,
      0,
      AppSpacing.screenMargin,
      AppSpacing.spacing16,
    ),
    child: Semantics(
      header: true,
      child: Text(text, style: context.typography.title1),
    ),
  );
}

/// How far one topic goes; Tareas also has this phone's reminders.
class TopicOptions extends StatelessWidget {
  const TopicOptions({required this.category, required this.title, super.key});

  final NotificationCategory category;
  final String title;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final colors = context.appColors;
    // Nothing about a focus round is kept in the inbox.
    final levels = category == NotificationCategory.focus
        ? const [NotificationLevel.all, NotificationLevel.none]
        : NotificationLevel.values;

    return BlocBuilder<NotificationSettingsCubit, NotificationSettingsState>(
      builder: (context, state) {
        final cubit = context.read<NotificationSettingsCubit>();
        final current = state.settings.levelOf(category);
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _SheetTitle(title),
            GroupedSection(
              children: [
                for (final level in levels)
                  Semantics(
                    inMutuallyExclusiveGroup: true,
                    checked: level == current,
                    child: GroupedRow(
                      title: notificationLevelLabel(l10n, level),
                      subtitle: switch (level) {
                        NotificationLevel.all => l10n.notifLevelAllHint,
                        NotificationLevel.inApp => l10n.notifLevelInAppHint,
                        NotificationLevel.none => null,
                      },
                      trailing: level == current
                          ? Icon(
                              CupertinoIcons.checkmark_alt,
                              size: 20,
                              color: colors.tint,
                            )
                          : null,
                      onTap: () => unawaited(cubit.setLevel(category, level)),
                    ),
                  ),
              ],
            ),
            if (category == NotificationCategory.tasks &&
                current == NotificationLevel.all) ...[
              const SizedBox(height: AppSpacing.spacing24),
              GroupedSection(
                children: [
                  GroupedRow(
                    title: l10n.taskReminders,
                    subtitle: l10n.notifRemindersHint,
                    trailing: _Toggle(
                      label: l10n.taskReminders,
                      value: state.reminders,
                      onChanged: (v) => unawaited(cubit.setReminders(on: v)),
                    ),
                  ),
                ],
              ),
            ],
          ],
        );
      },
    );
  }
}

/// When the quiet hours start and end.
class QuietHoursOptions extends StatelessWidget {
  const QuietHoursOptions({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return BlocBuilder<NotificationSettingsCubit, NotificationSettingsState>(
      builder: (context, state) {
        final cubit = context.read<NotificationSettingsCubit>();
        final s = state.settings;

        Future<void> pick(DayMinute now, ValueChanged<DayMinute> set) async {
          final picked = await showTimePicker(
            context: context,
            initialTime: TimeOfDay(hour: now.hour, minute: now.minute),
          );
          if (picked != null) set(DayMinute.at(picked.hour, picked.minute));
        }

        GroupedRow row(
          String title,
          DayMinute value,
          ValueChanged<DayMinute> set,
        ) => GroupedRow(
          title: title,
          trailing: Text(_NotificationSettingsPageState._time(context, value)),
          showChevron: true,
          onTap: () => unawaited(pick(value, set)),
        );

        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _SheetTitle(l10n.notifQuiet),
            GroupedSection(
              footer: l10n.notifQuietFooter,
              children: [
                row(
                  l10n.notifQuietStart,
                  s.quietStart,
                  (v) => unawaited(cubit.setQuietRange(v, s.quietEnd)),
                ),
                row(
                  l10n.notifQuietEnd,
                  s.quietEnd,
                  (v) => unawaited(cubit.setQuietRange(s.quietStart, v)),
                ),
              ],
            ),
          ],
        );
      },
    );
  }
}

class _Toggle extends StatelessWidget {
  const _Toggle({
    required this.label,
    required this.value,
    required this.onChanged,
  });

  final String label;
  final bool value;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) => Semantics(
    label: label,
    child: CupertinoSwitch(
      value: value,
      activeTrackColor: context.appColors.tint,
      onChanged: onChanged,
    ),
  );
}
