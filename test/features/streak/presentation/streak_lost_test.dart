import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kairotasks/app/theme/app_theme.dart';
import 'package:kairotasks/features/streak/presentation/widgets/streak_lost.dart';
import 'package:kairotasks/generated/app_localizations.dart';

void main() {
  Widget app(Widget home, {bool reduced = true}) => MaterialApp(
    theme: AppTheme.golden(Brightness.light),
    locale: const Locale('es'),
    localizationsDelegates: AppLocalizations.localizationsDelegates,
    supportedLocales: AppLocalizations.supportedLocales,
    builder: (context, child) => MediaQuery(
      data: MediaQuery.of(context).copyWith(disableAnimations: reduced),
      child: child!,
    ),
    home: home,
  );

  testWidgets('says the streak went out without blame and ends at 0', (
    tester,
  ) async {
    await tester.pumpWidget(app(const StreakLost(lost: 9)));
    await tester.pumpAndSettle();

    expect(find.text('Ups, se apagó la racha'), findsOneWidget);
    expect(find.textContaining('9 días seguidos'), findsOneWidget);
    expect(find.text('0'), findsOneWidget);
  });

  testWidgets('"Empezar una nueva" closes and starts a task', (tester) async {
    var started = 0;
    await tester.pumpWidget(
      app(
        Builder(
          builder: (context) => TextButton(
            onPressed: () =>
                showStreakLost(context, 5, onStart: () => started++),
            child: const Text('open'),
          ),
        ),
      ),
    );
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Empezar una nueva'));
    await tester.pumpAndSettle();

    expect(started, 1);
    expect(find.byType(StreakLost), findsNothing);
  });

  testWidgets('the smoke and the roll run with motion on', (tester) async {
    await tester.pumpWidget(app(const StreakLost(lost: 3), reduced: false));
    await tester.pump(const Duration(milliseconds: 2000));

    expect(find.text('Ups, se apagó la racha'), findsOneWidget);
    // The smoke repeats; leave the screen so no timer is left running.
    await tester.pumpWidget(const SizedBox());
  });
}
