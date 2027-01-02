import 'dart:async';

import 'package:bloc_test/bloc_test.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kairotasks/app/theme/app_theme.dart';
import 'package:kairotasks/features/notifications/data/services/local_scheduler.dart';
import 'package:kairotasks/features/notifications/domain/entities/app_notification.dart';
import 'package:kairotasks/features/notifications/domain/entities/notification_settings.dart';
import 'package:kairotasks/features/notifications/domain/notification_destination.dart';
import 'package:kairotasks/features/notifications/domain/notification_type.dart';
import 'package:kairotasks/features/notifications/presentation/cubit/inbox_cubit.dart';
import 'package:kairotasks/features/notifications/presentation/cubit/notification_settings_cubit.dart';
import 'package:kairotasks/features/notifications/presentation/notification_copy.dart';
import 'package:kairotasks/features/notifications/presentation/pages/notification_settings_page.dart';
import 'package:kairotasks/features/notifications/presentation/pages/notifications_page.dart';
import 'package:kairotasks/features/notifications/presentation/widgets/in_app_banner.dart';
import 'package:kairotasks/generated/app_localizations.dart';
import 'package:mocktail/mocktail.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'fakes.dart';

class MockInboxCubit extends MockCubit<InboxState> implements InboxCubit {}

Widget _app(Widget home) => MaterialApp(
  theme: AppTheme.light,
  locale: const Locale('es'),
  localizationsDelegates: AppLocalizations.localizationsDelegates,
  supportedLocales: AppLocalizations.supportedLocales,
  home: Builder(
    builder: (context) => MediaQuery(
      data: MediaQuery.of(context).copyWith(disableAnimations: true),
      child: home,
    ),
  ),
);

void main() {
  final es = lookupAppLocalizations(const Locale('es'));
  final now = DateTime(2026, 12, 30, 15);

  setUpAll(() => registerFallbackValue(notification('x')));

  void tall(WidgetTester tester) {
    tester.view
      ..devicePixelRatio = 1
      ..physicalSize = const Size(390, 1400);
    addTearDown(tester.view.reset);
  }

  group('copy', () {
    test('counts nudges in one line', () {
      String title(int count) =>
          notificationCopy(es, notification('n', count: count)).title;
      expect(title(1), 'Ana te dio un empujoncito');
      expect(title(3), 'Ana te dio 3 empujoncitos');
    });

    test('someone who deleted their account still reads well', () {
      final copy = notificationCopy(es, notification('n', actor: null));
      expect(copy.title, 'Alguien te dio un empujoncito');
    });

    test('a reaction says who, how many and to what', () {
      String copy({String? title, int count = 1, int? days}) {
        final c = notificationCopy(
          es,
          notification(
            'n',
            type: NotificationType.reaction,
            title: title,
            count: count,
            days: days,
          ),
        );
        return '${c.title} · ${c.body}';
      }

      expect(copy(title: 'Regar'), 'Ana reaccionó · Regar');
      expect(
        copy(title: 'Regar', count: 4),
        'Ana y 3 más reaccionaron · Regar',
      );
      expect(copy(days: 7), 'Ana reaccionó · A tu racha de 7 días');
      expect(copy(), 'Ana reaccionó · A lo que lograste en un día');
    });

    test('sections by day, without the empty ones', () {
      final sections = notificationSections(es, [
        notification('1', at: DateTime(2026, 12, 30, 0, 1)),
        notification('2', at: DateTime(2026, 12, 29, 23, 59)),
        notification('3', at: DateTime(2026, 12, 1)),
      ], now);
      expect(sections.map((s) => s.title), ['Hoy', 'Ayer', 'Antes']);
    });
  });

  test('each notification opens its exact place', () {
    NotificationDestination of(NotificationType type) =>
        NotificationDestination.of(type, taskId: 't1', actorId: 'ana');
    expect(of(NotificationType.nudge), const TaskDestination('t1'));
    expect(of(NotificationType.friendAccepted), const FriendDestination('ana'));
    expect(
      of(NotificationType.taskUnshared),
      const PageDestination('/social/friends'),
    );
    expect(of(NotificationType.reaction), const PageDestination('/social'));
    expect(
      of(NotificationType.streakClose),
      const PageDestination('/dashboard/streak'),
    );
    expect(
      of(NotificationType.groupInvite),
      const PageDestination('/social/friends'),
    );
    expect(
      NotificationDestination.of(NotificationType.groupOwner, groupId: 'g1'),
      const PageDestination('/social/group/g1'),
    );
    expect(
      of(NotificationType.groupJoined),
      const PageDestination('/social/friends'),
    );
    expect(
      NotificationType.fromWire('from_the_future'),
      NotificationType.system,
    );
  });

  group('inbox', () {
    late MockInboxCubit inbox;

    Future<void> pump(
      WidgetTester tester,
      InboxState state, {
      void Function(AppNotification)? onOpen,
    }) async {
      tall(tester);
      inbox = MockInboxCubit();
      when(() => inbox.state).thenReturn(state);
      when(() => inbox.markRead(any())).thenAnswer((_) async {});
      when(() => inbox.markAllRead()).thenAnswer((_) async {});
      await tester.pumpWidget(
        _app(
          BlocProvider<InboxCubit>.value(
            value: inbox,
            child: NotificationsPage(onOpen: onOpen ?? (_) {}, now: now),
          ),
        ),
      );
      await tester.pump(const Duration(seconds: 1));
    }

    testWidgets('tap opens, swipe marks read, "Marcar todo" marks all', (
      tester,
    ) async {
      final opened = <String>[];
      final n = notification('n1');
      await pump(
        tester,
        InboxState(items: [n], loaded: true),
        onOpen: (n) => opened.add(n.id),
      );
      await tester.tap(find.text('Ana te dio un empujoncito'));
      expect(opened, ['n1']);

      await tester.drag(
        find.text('Ana te dio un empujoncito'),
        const Offset(-330, 0),
      );
      await tester.pump(const Duration(seconds: 1));
      verify(() => inbox.markRead(n)).called(1);

      await tester.tap(find.text('Marcar todo'));
      verify(() => inbox.markAllRead()).called(1);
    });

    testWidgets('empty: Kairo rests and there is nothing to mark', (
      tester,
    ) async {
      await pump(tester, const InboxState(loaded: true));
      expect(find.text('Todo tranquilo'), findsOneWidget);
      expect(find.text('Marcar todo'), findsNothing);
    });
  });

  group('banner', () {
    late StreamController<AppNotification> arrivals;
    late List<String> opened;
    var quiet = false;

    Future<void> pump(WidgetTester tester) async {
      quiet = false;
      opened = [];
      arrivals = StreamController.broadcast();
      addTearDown(() => unawaited(arrivals.close()));
      await tester.pumpWidget(
        _app(
          InAppBannerHost(
            arrivals: arrivals.stream,
            isQuiet: () => quiet,
            onOpen: (n) => opened.add(n.id),
            child: const Scaffold(),
          ),
        ),
      );
    }

    Future<void> arrive(WidgetTester tester) async {
      arrivals.add(notification('n1'));
      await tester.pump();
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));
    }

    testWidgets('shows, opens on tap and goes away', (tester) async {
      await pump(tester);
      await arrive(tester);
      await tester.tap(find.byType(InAppBanner));
      expect(opened, ['n1']);
      await tester.pumpAndSettle();
      expect(find.byType(InAppBanner), findsNothing);
    });

    testWidgets('leaves by itself, or with a swipe up', (tester) async {
      await pump(tester);
      await arrive(tester);
      await tester.pump(InAppBannerHost.visibleFor);
      await tester.pumpAndSettle();
      expect(find.byType(InAppBanner), findsNothing);

      await arrive(tester);
      await tester.drag(find.byType(InAppBanner), const Offset(0, -60));
      await tester.pumpAndSettle();
      expect(find.byType(InAppBanner), findsNothing);
      expect(opened, isEmpty);
    });

    testWidgets('does not interrupt a focus round', (tester) async {
      await pump(tester);
      quiet = true;
      await arrive(tester);
      expect(find.byType(InAppBanner), findsNothing);
    });
  });

  group('settings', () {
    late FakeNotificationsRepository repo;

    Future<void> pump(WidgetTester tester, {bool allowed = true}) async {
      tall(tester);
      SharedPreferences.setMockInitialValues({});
      repo = FakeNotificationsRepository();
      final cubit = NotificationSettingsCubit(
        repo,
        LocalScheduler(FakeNotifier(), repo, l10n: () => es),
        FakePermission(allowed: allowed),
      );
      addTearDown(cubit.close);
      await tester.pumpWidget(
        _app(
          BlocProvider.value(
            value: cubit,
            child: const NotificationSettingsPage(),
          ),
        ),
      );
      await tester.runAsync(cubit.load);
      await tester.pumpAndSettle();
    }

    testWidgets('a topic can stay in the app only', (tester) async {
      await pump(tester);
      await tester.tap(find.text('Social'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Solo en la app'));
      await tester.pumpAndSettle();
      expect(repo.current.social, NotificationLevel.inApp);
      expect(repo.current.tasks, NotificationLevel.all);
    });

    testWidgets('focus is all or nothing', (tester) async {
      await pump(tester);
      await tester.tap(find.text('Foco'));
      await tester.pumpAndSettle();
      expect(find.text('Nada'), findsOneWidget);
      expect(find.text('Solo en la app'), findsNothing);
    });

    testWidgets('quiet hours off hides the range', (tester) async {
      await pump(tester);
      expect(find.textContaining('De 22:00'), findsOneWidget);
      await tester.tap(find.byType(CupertinoSwitch).first);
      await tester.pumpAndSettle();
      expect(repo.current.quietHours, isFalse);
      expect(find.textContaining('De 22:00'), findsNothing);
    });

    testWidgets('says when the phone blocks them', (tester) async {
      await pump(tester, allowed: false);
      await tester.tap(find.text('Permitir notificaciones'));
      await tester.pumpAndSettle();
      expect(find.text('Permitir notificaciones'), findsNothing);
    });
  });
}
