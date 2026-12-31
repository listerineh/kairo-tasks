import 'package:bloc_test/bloc_test.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:kairotasks/features/notifications/domain/entities/app_notification.dart';
import 'package:kairotasks/features/notifications/domain/notification_type.dart';
import 'package:kairotasks/features/notifications/presentation/cubit/inbox_cubit.dart';
import 'package:kairotasks/features/notifications/presentation/cubit/notification_settings_cubit.dart';
import 'package:kairotasks/features/notifications/presentation/pages/notification_settings_page.dart';
import 'package:kairotasks/features/notifications/presentation/pages/notifications_page.dart';
import 'package:kairotasks/features/notifications/presentation/widgets/in_app_banner.dart';
import 'package:mocktail/mocktail.dart';

import '../features/notifications/fakes.dart';
import '../helpers/golden.dart';

class _MockInbox extends MockCubit<InboxState> implements InboxCubit {}

class _MockSettings extends MockCubit<NotificationSettingsState>
    implements NotificationSettingsCubit {}

void main() {
  final now = DateTime(2026, 12, 30, 15);
  const luis = NotificationActor(id: 'luis', name: 'Luis');

  // Reduced motion freezes Kairo.
  Widget still(BuildContext context, Widget child) => MediaQuery(
    data: MediaQuery.of(context).copyWith(disableAnimations: true),
    child: child,
  );

  Widget inbox(BuildContext context, List<AppNotification> items) {
    final cubit = _MockInbox();
    when(() => cubit.state).thenReturn(InboxState(items: items, loaded: true));
    return still(
      context,
      BlocProvider<InboxCubit>.value(
        value: cubit,
        child: NotificationsPage(onOpen: (_) {}, now: now),
      ),
    );
  }

  goldenTest(
    'notifications_inbox',
    size: const Size(390, 844),
    builder: (context) => inbox(context, [
      notification('1', at: DateTime(2026, 12, 30, 14, 55), count: 3),
      notification(
        '2',
        type: NotificationType.friendRequest,
        actor: luis,
        at: DateTime(2026, 12, 30, 14),
      ),
      notification(
        '3',
        type: NotificationType.taskCompleted,
        at: DateTime(2026, 12, 29, 9, 12),
        read: true,
      ),
      notification(
        '4',
        type: NotificationType.streakMilestone,
        actor: null,
        days: 7,
        at: DateTime(2026, 12, 28, 9),
        read: true,
      ),
    ]),
  );

  goldenTest(
    'notifications_empty',
    size: const Size(390, 844),
    builder: (context) => inbox(context, const []),
  );

  goldenTest(
    'notifications_banner',
    size: const Size(390, 130),
    builder: (context) => Center(
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: InAppBanner(
          notification: notification('1'),
          onTap: () {},
          onDismiss: () {},
        ),
      ),
    ),
  );

  goldenTest(
    'notifications_settings',
    size: const Size(390, 1000),
    builder: (context) {
      final cubit = _MockSettings();
      when(() => cubit.state).thenReturn(const NotificationSettingsState());
      return BlocProvider<NotificationSettingsCubit>.value(
        value: cubit,
        child: const NotificationSettingsPage(),
      );
    },
  );
}
