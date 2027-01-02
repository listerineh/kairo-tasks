import 'package:dartz/dartz.dart' show Left, Right;
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:kairotasks/app/theme/app_theme.dart';
import 'package:kairotasks/core/errors/failures.dart';
import 'package:kairotasks/core/network/reachability.dart';
import 'package:kairotasks/features/goals/domain/entities/goal.dart';
import 'package:kairotasks/features/groups/domain/entities/group.dart';
import 'package:kairotasks/features/groups/domain/group_failures.dart';
import 'package:kairotasks/features/groups/domain/services/link_sharer.dart';
import 'package:kairotasks/features/groups/presentation/cubit/groups_cubit.dart';
import 'package:kairotasks/features/groups/presentation/cubit/join_group_cubit.dart';
import 'package:kairotasks/features/groups/presentation/pages/group_page.dart';
import 'package:kairotasks/features/groups/presentation/widgets/group_form_sheet.dart';
import 'package:kairotasks/features/groups/presentation/widgets/group_invite_card.dart';
import 'package:kairotasks/features/groups/presentation/widgets/group_invite_sheet.dart';
import 'package:kairotasks/features/groups/presentation/widgets/groups_section.dart';
import 'package:kairotasks/features/groups/presentation/widgets/join_group_sheet.dart';
import 'package:kairotasks/features/social/presentation/bloc/social_bloc.dart';
import 'package:kairotasks/generated/app_localizations.dart';
import 'package:mocktail/mocktail.dart';

import 'fakes.dart';
import 'pump_group.dart';

class _Sharer implements LinkSharer {
  final texts = <String>[];

  @override
  Future<void> share(String text, {Rect? origin}) async => texts.add(text);
}

void main() {
  late FakeGroups repo;
  late MockSocialBloc social;

  setUpAll(() => registerFallbackValue(const SocialStarted()));
  setUp(() {
    repo = FakeGroups();
    social = socialWith();
    addTearDown(Reachability.instance.reset);
  });

  Future<void> pump(
    WidgetTester tester,
    WidgetBuilder home, {
    double height = 1400,
  }) async {
    tester.view
      ..devicePixelRatio = 1
      ..physicalSize = Size(390, height);
    addTearDown(tester.view.reset);
    final router = GoRouter(
      initialLocation: '/group',
      routes: [
        GoRoute(
          path: '/social/friends',
          builder: (_, _) => const Scaffold(body: Text('Amigos')),
        ),
        GoRoute(
          path: '/group',
          builder: (context, _) => withGroup(
            context,
            repo: repo,
            social: social,
            child: home(context),
          ),
        ),
      ],
    );
    addTearDown(router.dispose);
    await tester.pumpWidget(
      MaterialApp.router(
        theme: AppTheme.light,
        locale: const Locale('es'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        routerConfig: router,
      ),
    );
    await tester.pumpAndSettle();
  }

  Future<void> openPage(WidgetTester tester, GroupRole role) {
    repo.detail = Right(casaFor(role));
    return pump(tester, (_) => const GroupView());
  }

  group('the page', () {
    testWidgets('of the owner lets them change people', (tester) async {
      await openPage(tester, GroupRole.owner);
      expect(find.text('Invitar'), findsOneWidget);
      expect(find.text('4 personas'), findsOneWidget);
      // Its own button for a screen reader, not the whole header.
      expect(
        tester.getSemantics(find.text('Invitar')).label,
        'Invitar',
      );
      await tester.tap(find.text('Luis Vega'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Hacer admin'));
      await tester.pumpAndSettle();
      expect(repo.calls, ['role casa luis admin']);
      expect(find.text('Hacer admin'), findsNothing);
    });

    testWidgets('of a member shows who is in it and nothing to change', (
      tester,
    ) async {
      await openPage(tester, GroupRole.member);
      expect(find.text('Invitar'), findsNothing);
      await tester.tap(find.text('Luis Vega'));
      await tester.pumpAndSettle();
      expect(find.text('Hacer admin'), findsNothing);
      expect(find.text('Sacar del grupo'), findsNothing);
      expect(find.text('Reportar'), findsOneWidget);
      expect(find.text('Bloquear'), findsOneWidget);
      await tester.tap(find.text('Añadir amigo'));
      await tester.pumpAndSettle();
      verify(() => social.add(any(that: isA<FriendRequestSent>()))).called(1);
    });

    testWidgets('asks before taking someone out', (tester) async {
      await openPage(tester, GroupRole.admin);
      await tester.tap(find.text('Luis Vega'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Sacar del grupo'));
      await tester.pumpAndSettle();
      expect(repo.calls, isEmpty);
      await tester.tap(
        find.widgetWithText(CupertinoDialogAction, 'Sacar del grupo'),
      );
      await tester.pumpAndSettle();
      expect(repo.calls, ['remove casa luis']);
    });

    testWidgets('leaving says who takes over, and goes back to Amigos', (
      tester,
    ) async {
      await openPage(tester, GroupRole.owner);
      await tester.tap(find.byIcon(CupertinoIcons.ellipsis).first);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Salir del grupo'));
      await tester.pumpAndSettle();
      expect(find.text('Si sales, Ana Ruiz queda a cargo.'), findsOneWidget);
      await tester.tap(
        find.widgetWithText(CupertinoDialogAction, 'Salir del grupo'),
      );
      await tester.pumpAndSettle();
      expect(repo.calls, ['leave casa']);
      expect(find.text('Amigos'), findsOneWidget);
    });

    testWidgets('someone I blocked has no name, and can be taken out', (
      tester,
    ) async {
      final detail = casaFor(GroupRole.owner);
      repo.detail = Right(
        GroupDetail(
          group: detail.group,
          members: [
            detail.members.first,
            const GroupMember(id: 'x', role: GroupRole.member, blocked: true),
          ],
        ),
      );
      await pump(tester, (_) => const GroupView());
      await tester.tap(find.text('Persona bloqueada'));
      await tester.pumpAndSettle();
      expect(find.text('Añadir amigo'), findsNothing);
      expect(find.text('Hacer admin'), findsNothing);
      expect(find.text('Sacar del grupo'), findsOneWidget);
    });

    testWidgets('says the same whatever the reason it is gone', (tester) async {
      await pump(tester, (_) => const GroupView());
      expect(find.text('Este grupo no está disponible'), findsOneWidget);
    });
  });

  group('inviting', () {
    late _Sharer sharer;
    setUp(() => sharer = _Sharer());

    Future<void> open(WidgetTester tester) {
      repo.detail = Right(casaFor(GroupRole.owner));
      return pump(
        tester,
        (_) => Scaffold(
          body: GroupInviteSheet(
            controller: ScrollController(),
            sharer: sharer,
          ),
        ),
      );
    }

    testWidgets('lists the friends outside, and who was asked', (tester) async {
      await open(tester);
      expect(find.text('Ana Ruiz'), findsNothing);
      expect(find.text('Invitado'), findsOneWidget);
      await tester.tap(find.text('Invitar'));
      await tester.pumpAndSettle();
      expect(repo.calls, ['invite casa noa']);
      expect(find.text('Invitado'), findsNWidgets(2));
    });

    testWidgets('shares the link, and changes it only after asking', (
      tester,
    ) async {
      await open(tester);
      await tester.tap(find.text('Compartir enlace'));
      await tester.pumpAndSettle();
      expect(
        sharer.texts.single,
        'Únete a Casa en Kairo: https://listerineh.dev/kairo/g/${'a' * 32}',
      );
      await tester.tap(find.text('Cambiar enlace'));
      await tester.pumpAndSettle();
      expect(repo.calls, ['link casa false']);
      await tester.tap(
        find.widgetWithText(CupertinoDialogAction, 'Cambiar enlace'),
      );
      await tester.pumpAndSettle();
      expect(repo.calls, ['link casa false', 'link casa true']);
    });
  });

  group('joining', () {
    Future<void> open(WidgetTester tester) => pump(
      tester,
      (_) => Scaffold(
        body: BlocProvider(
          create: (_) => JoinGroupCubit(repo),
          child: JoinGroupSheet(controller: ScrollController()),
        ),
      ),
    );

    testWidgets('shows who is in it before the tap', (tester) async {
      repo
        ..previewed = const Right(
          GroupPreview(
            name: 'Coro',
            tone: GoalTone.iris,
            people: 7,
            friends: ['Ana', 'Luis', 'Noa'],
          ),
        )
        ..failure = const GroupFullFailure();
      await open(tester);
      await tester.enterText(find.byType(TextField), 'a' * 32);
      await tester.pump();
      await tester.tap(find.text('Ver el grupo'));
      await tester.pumpAndSettle();
      expect(
        find.text('7 personas, entre ellas Ana, Luis y 1 más'),
        findsOneWidget,
      );
      expect(repo.calls, hasLength(1));
      await tester.tap(find.text('Unirme'));
      await tester.pumpAndSettle();
      expect(
        find.text('El grupo está completo: caben 20 personas.'),
        findsOneWidget,
      );
    });

    testWidgets('a bad link says to ask for another', (tester) async {
      repo.previewed = const Left(GroupLinkFailure());
      await open(tester);
      await tester.enterText(find.byType(TextField), 'a' * 32);
      await tester.pump();
      await tester.tap(find.text('Ver el grupo'));
      await tester.pumpAndSettle();
      expect(
        find.text('Este enlace ya no sirve. Pide uno nuevo.'),
        findsOneWidget,
      );
    });
  });

  testWidgets('a new group needs a name, and keeps it if it fails', (
    tester,
  ) async {
    Failure? failure = const TooManyGroupsFailure();
    final saved = <String>[];
    await pump(
      tester,
      (_) => Scaffold(
        body: GroupFormSheet(
          controller: ScrollController(),
          save: (name, tone) async {
            saved.add('$name ${tone.name}');
            return failure;
          },
        ),
      ),
    );
    await tester.tap(find.text('Crear grupo'));
    await tester.pump();
    expect(saved, isEmpty);
    await tester.enterText(find.byType(TextField), '  Casa ');
    await tester.pump();
    await tester.tap(find.bySemanticsLabel('Arcilla'));
    await tester.pump();
    await tester.tap(find.text('Crear grupo'));
    await tester.pumpAndSettle();
    expect(saved, ['Casa clay']);
    expect(find.text('Ya estás en 20 grupos, el máximo.'), findsOneWidget);
    failure = null;
  });

  group('in Amigos', () {
    const invite = GroupInvite(
      id: 'coro',
      name: 'Coro',
      tone: GoalTone.iris,
      people: 7,
      invitedBy: 'Ana',
    );

    Future<List<String>> open(WidgetTester tester) async {
      repo.answer = const Right(MyGroups(groups: [casa], invites: [invite]));
      final opened = <String>[];
      await pump(
        tester,
        (_) => Scaffold(
          body: BlocProvider(
            create: (_) => GroupsCubit(repo)..load(),
            child: ListView(
              children: [
                GroupInviteCard(invite: invite, onJoined: opened.add),
                GroupsSection(onOpen: opened.add),
              ],
            ),
          ),
        ),
      );
      return opened;
    }

    testWidgets('a row opens the group, and so does accepting', (tester) async {
      final opened = await open(tester);
      await tester.tap(find.text('Casa'));
      await tester.tap(find.bySemanticsLabel('Unirme a Coro'));
      await tester.pumpAndSettle();
      expect(repo.calls, ['answer coro true']);
      expect(opened, ['casa', 'coro']);
    });

    testWidgets('without a connection everything that changes waits', (
      tester,
    ) async {
      Reachability.instance.setConnected(value: false);
      final opened = await open(tester);
      await tester.tap(find.bySemanticsLabel('Unirme a Coro'));
      await tester.tap(find.text('Nuevo grupo'));
      await tester.tap(find.text('Tengo un enlace'));
      await tester.pumpAndSettle();
      expect(repo.calls, isEmpty);
      expect(find.byType(BottomSheet), findsNothing);
      await tester.tap(find.text('Casa'));
      expect(opened, ['casa']);
    });
  });
}
