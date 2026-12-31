import 'package:dartz/dartz.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get_it/get_it.dart';
import 'package:kairotasks/app/theme/app_theme.dart';
import 'package:kairotasks/core/errors/failures.dart';
import 'package:kairotasks/features/safety/domain/entities/report.dart';
import 'package:kairotasks/features/safety/domain/repositories/safety_repository.dart';
import 'package:kairotasks/features/safety/presentation/cubit/blocked_people_cubit.dart';
import 'package:kairotasks/features/safety/presentation/pages/blocked_people_page.dart';
import 'package:kairotasks/features/safety/presentation/widgets/person_safety.dart';
import 'package:kairotasks/features/social/domain/entities/person.dart';
import 'package:kairotasks/generated/app_localizations.dart';
import 'package:mocktail/mocktail.dart';

class MockSafetyRepository extends Mock implements SafetyRepository {}

void main() {
  const leo = Person(id: 'leo', displayName: 'Leo', username: 'leo');
  const target = ReportTarget(
    kind: ReportKind.profile,
    id: 'leo',
    personName: 'Leo',
  );
  late MockSafetyRepository repo;

  setUpAll(() {
    registerFallbackValue(target);
    registerFallbackValue(ReportReason.spam);
  });

  setUp(() {
    repo = MockSafetyRepository();
    GetIt.I.registerSingleton<SafetyRepository>(repo);
    when(() => repo.block(any())).thenAnswer((_) async => const Right(unit));
    when(
      () => repo.report(
        any(),
        any(),
        note: any(named: 'note'),
        block: any(named: 'block'),
      ),
    ).thenAnswer((_) async => const Right(unit));
  });
  tearDown(() => GetIt.I.unregister<SafetyRepository>());

  Future<void> pump(WidgetTester tester, Widget child) async {
    tester.view
      ..devicePixelRatio = 1
      ..physicalSize = const Size(390, 900);
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        locale: const Locale('en'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: child,
      ),
    );
    await tester.pumpAndSettle();
  }

  const dots = Scaffold(
    body: Center(
      child: PersonSafetyButton(userId: 'leo', name: 'Leo'),
    ),
  );

  Future<void> choose(WidgetTester tester, String option) async {
    await tester.tap(find.byTooltip('More options for Leo'));
    await tester.pumpAndSettle();
    await tester.tap(find.text(option));
    await tester.pumpAndSettle();
  }

  testWidgets('blocking asks first, and cancelling does nothing', (
    tester,
  ) async {
    await pump(tester, dots);
    await choose(tester, 'Block');
    expect(find.text('Block Leo?'), findsOneWidget);
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    verifyNever(() => repo.block(any()));

    await choose(tester, 'Block');
    await tester.tap(find.text('Block'));
    await tester.pumpAndSettle();
    verify(() => repo.block('leo')).called(1);
    expect(find.text('You blocked Leo'), findsOneWidget);
  });

  testWidgets('a block that fails says so', (tester) async {
    when(() => repo.block(any()))
        .thenAnswer((_) async => const Left(ServerFailure()));
    await pump(tester, dots);
    await choose(tester, 'Block');
    await tester.tap(find.text('Block'));
    await tester.pumpAndSettle();
    expect(find.text('You blocked Leo'), findsNothing);
    expect(find.text("That didn't work. Try again."), findsOneWidget);
  });

  testWidgets('a report needs a reason, and can block too', (tester) async {
    await pump(tester, dots);
    await choose(tester, 'Report');
    await tester.tap(find.text('Send report'));
    await tester.pumpAndSettle();
    verifyNever(
      () => repo.report(
        any(),
        any(),
        note: any(named: 'note'),
        block: any(named: 'block'),
      ),
    );

    await tester.tap(find.text('Something else'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), '  Mi casa ');
    await tester.tap(find.byType(CupertinoSwitch));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Send report'));
    await tester.pumpAndSettle();
    verify(
      () =>
          repo.report(target, ReportReason.other, note: 'Mi casa', block: true),
    ).called(1);
    expect(find.text("What's wrong with this profile?"), findsNothing);
    expect(
      find.text("Thanks for telling us. We'll look into it."),
      findsOneWidget,
    );
  });

  // A snack bar would stay behind the sheet, where nobody sees it.
  testWidgets('from a sheet that stays open, the answer is on top', (
    tester,
  ) async {
    await pump(
      tester,
      Scaffold(
        body: Builder(
          builder: (context) => TextButton(
            onPressed: () => showModalBottomSheet<void>(
              context: context,
              isScrollControlled: true,
              builder: (_) => const SizedBox(height: 880, child: dots),
            ),
            child: const Text('open'),
          ),
        ),
      ),
    );
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    await choose(tester, 'Report');
    await tester.tap(find.text("It's spam or advertising"));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Send report'));
    await tester.pumpAndSettle();
    expect(
      find.text("Thanks for telling us. We'll look into it.").hitTestable(),
      findsOneWidget,
    );
    await tester.tap(find.text('Close'));
    await tester.pumpAndSettle();

    when(() => repo.block(any()))
        .thenAnswer((_) async => const Left(ServerFailure()));
    await choose(tester, 'Block');
    await tester.tap(find.text('Block'));
    await tester.pumpAndSettle();
    expect(
      find.text("That didn't work. Try again.").hitTestable(),
      findsOneWidget,
    );
  });

  testWidgets('a note for another reason is not sent', (tester) async {
    await pump(tester, dots);
    await choose(tester, 'Report');
    await tester.tap(find.text('Something else'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'Mi casa');
    await tester.tap(find.text("It's spam or advertising"));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Send report'));
    await tester.pumpAndSettle();
    // No note and no block: the arguments left at their defaults.
    verify(() => repo.report(target, ReportReason.spam)).called(1);
  });

  testWidgets('too many reports keeps the sheet and explains', (tester) async {
    when(
      () => repo.report(
        any(),
        any(),
        note: any(named: 'note'),
        block: any(named: 'block'),
      ),
    ).thenAnswer((_) async => const Left(TooManyReportsFailure()));
    await pump(tester, dots);
    await choose(tester, 'Report');
    await tester.tap(find.text("It's spam or advertising"));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Send report'));
    await tester.pumpAndSettle();
    expect(
      find.text("You've sent a lot of reports today. Try again tomorrow."),
      findsOneWidget,
    );
  });

  group('blocked people', () {
    Future<void> open(WidgetTester tester) async {
      final cubit = BlockedPeopleCubit(repo);
      addTearDown(cubit.close);
      await cubit.load();
      await pump(
        tester,
        BlocProvider.value(value: cubit, child: const BlockedPeoplePage()),
      );
    }

    testWidgets('unblocking takes them off the list', (tester) async {
      when(() => repo.blockedPeople())
          .thenAnswer((_) async => const Right([leo]));
      when(() => repo.unblock('leo'))
          .thenAnswer((_) async => const Right(unit));
      await open(tester);
      expect(find.text('Leo'), findsOneWidget);
      await tester.tap(find.text('Unblock'));
      await tester.pumpAndSettle();
      expect(find.text("You haven't blocked anyone"), findsOneWidget);
    });

    testWidgets('when it fails they stay, and it says so', (tester) async {
      when(() => repo.blockedPeople())
          .thenAnswer((_) async => const Right([leo]));
      when(() => repo.unblock('leo'))
          .thenAnswer((_) async => const Left(ServerFailure()));
      await open(tester);
      await tester.tap(find.text('Unblock'));
      await tester.pumpAndSettle();
      expect(find.text('Leo'), findsOneWidget);
      expect(find.text("That didn't work. Try again."), findsOneWidget);
    });

    testWidgets('a failed load offers a retry', (tester) async {
      when(() => repo.blockedPeople())
          .thenAnswer((_) async => const Left(ServerFailure()));
      await open(tester);
      when(() => repo.blockedPeople())
          .thenAnswer((_) async => const Right([leo]));
      await tester.tap(find.text('Try again'));
      await tester.pumpAndSettle();
      expect(find.text('Leo'), findsOneWidget);
    });
  });
}
