import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../app/theme/app_spacing.dart';
import '../../../../core/extensions/context_extensions.dart';
import '../../../../core/widgets/grouped_section.dart';
import '../../../../core/widgets/kairo_large_title_scaffold.dart';
import '../../../../core/widgets/kairo_loader.dart';
import '../../../dashboard/domain/mascot/mascot_mood.dart';
import '../../../dashboard/presentation/widgets/mascot/kairo_mascot.dart';
import '../../domain/entities/app_notification.dart';
import '../cubit/inbox_cubit.dart';
import '../notification_copy.dart';
import '../widgets/notification_row.dart';

/// Novedades: everything that happened, by day.
class NotificationsPage extends StatelessWidget {
  const NotificationsPage({required this.onOpen, this.now, super.key});

  /// Goes where the notification points.
  final void Function(AppNotification) onOpen;

  /// Fixed in goldens; otherwise the current time.
  final DateTime? now;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return BlocBuilder<InboxCubit, InboxState>(
      builder: (context, state) {
        final inbox = context.read<InboxCubit>();
        return KairoLargeTitleScaffold(
          title: l10n.notifInboxTitle,
          actions: [
            if (state.unread > 0)
              TextButton(
                onPressed: () => unawaited(inbox.markAllRead()),
                child: Text(l10n.notifMarkAll),
              ),
          ],
          slivers: [
            if (state.unavailable)
              SliverFillRemaining(
                hasScrollBody: false,
                child: _Empty(
                  title: l10n.notifOfflineTitle,
                  body: l10n.notifOfflineBody,
                ),
              )
            else if (!state.loaded)
              const SliverFillRemaining(
                hasScrollBody: false,
                child: Center(child: KairoLoader()),
              )
            else if (state.items.isEmpty)
              SliverFillRemaining(
                hasScrollBody: false,
                child: _Empty(
                  title: l10n.notifEmptyTitle,
                  body: l10n.notifEmptyBody,
                ),
              )
            else
              _sections(context, inbox, state.items),
          ],
        );
      },
    );
  }

  Widget _sections(
    BuildContext context,
    InboxCubit inbox,
    List<AppNotification> items,
  ) {
    final time = now ?? DateTime.now();
    final sections = notificationSections(context.l10n, items, time);
    return SliverList.separated(
      itemCount: sections.length,
      separatorBuilder: (_, _) => const SizedBox(height: AppSpacing.spacing24),
      itemBuilder: (context, i) => GroupedSection(
        header: sections[i].title,
        separatorInset: NotificationRow.separatorInset,
        children: [
          for (final n in sections[i].items)
            NotificationRow(
              key: ValueKey(n.id),
              notification: n,
              now: time,
              onOpen: () => onOpen(n),
              onMarkRead: () => unawaited(inbox.markRead(n)),
            ),
        ],
      ),
    );
  }
}

class _Empty extends StatelessWidget {
  const _Empty({required this.title, required this.body});

  final String title;
  final String body;

  @override
  Widget build(BuildContext context) {
    final type = context.typography;
    return Padding(
      padding: const EdgeInsets.all(AppSpacing.spacing32),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          const ExcludeSemantics(
            child: KairoMascot(mood: MascotMood.sleeping, size: 140),
          ),
          const SizedBox(height: AppSpacing.spacing16),
          Text(
            title,
            textAlign: TextAlign.center,
            style: type.title3.copyWith(color: context.appColors.label),
          ),
          const SizedBox(height: AppSpacing.spacing8),
          Text(
            body,
            textAlign: TextAlign.center,
            style: type.subheadline.copyWith(
              color: context.appColors.labelSecondary,
            ),
          ),
        ],
      ),
    );
  }
}
