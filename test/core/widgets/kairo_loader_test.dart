import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kairotasks/app/theme/app_theme.dart';
import 'package:kairotasks/core/widgets/kairo_button.dart';
import 'package:kairotasks/core/widgets/kairo_loader.dart';
import 'package:kairotasks/core/widgets/kairo_loader_painter.dart';
import 'package:kairotasks/features/dashboard/presentation/widgets/mascot/mascot_pose.dart';
import 'package:kairotasks/generated/app_localizations.dart';

Widget _app(Widget child, {bool reduced = false}) => MaterialApp(
  theme: AppTheme.golden(Brightness.light),
  locale: const Locale('es'),
  localizationsDelegates: AppLocalizations.localizationsDelegates,
  supportedLocales: AppLocalizations.supportedLocales,
  builder: (context, c) => MediaQuery(
    data: MediaQuery.of(context).copyWith(disableAnimations: reduced),
    child: c!,
  ),
  home: Scaffold(body: Center(child: child)),
);

void main() {
  group('ovilloFrameAt', () {
    test('starts at rest: paw down, ball beside Kairo', () {
      final f = ovilloFrameAt(0);
      expect(f.bat, 0);
      expect(f.ballDx, 0);
      expect(f.pose[MascotPart.tilt], 0);
      expect(f.pose[MascotPart.pawLeftY], 0);
    });

    test('the paw is out at 0.32', () {
      expect(ovilloFrameAt(0.32).bat, closeTo(1, 0.01));
    });

    test('the ball is farthest and the head follows it at 0.62', () {
      final f = ovilloFrameAt(0.62);
      expect(f.ballDx, closeTo(18, 0.01));
      expect(f.pose[MascotPart.tilt], lessThan(0));
      expect(f.pose[MascotPart.lookX], lessThan(0));
      expect(f.bat, closeTo(0, 1e-9));
    });

    test('loops without a jump', () {
      final end = ovilloFrameAt(0.9999);
      final start = ovilloFrameAt(0);
      expect(end.ballDx, closeTo(start.ballDx, 0.01));
      expect(end.bat, closeTo(start.bat, 0.01));
      expect(ovilloFrameAt(1.25).ballDx, ovilloFrameAt(0.25).ballDx);
    });
  });

  group('KairoLoader', () {
    testWidgets('is announced once as loading', (tester) async {
      await tester.pumpWidget(_app(const KairoLoader()));
      expect(find.bySemanticsLabel('Cargando'), findsOneWidget);
      await tester.pumpWidget(const SizedBox());
    });

    testWidgets('keeps animating while shown', (tester) async {
      await tester.pumpWidget(_app(const KairoLoader()));
      expect(tester.hasRunningAnimations, isTrue);
      await tester.pumpWidget(const SizedBox());
    });

    testWidgets('stands still under reduced motion', (tester) async {
      await tester.pumpWidget(_app(const KairoLoader(), reduced: true));
      expect(tester.hasRunningAnimations, isFalse);
      await tester.pumpAndSettle();
    });

    testWidgets('a loading button shows the inline loader and ignores taps', (
      tester,
    ) async {
      var taps = 0;
      await tester.pumpWidget(
        _app(
          KairoButton(label: 'Guardar', loading: true, onPressed: () => taps++),
        ),
      );
      expect(find.byType(KairoLoader), findsOneWidget);
      expect(find.text('Guardar'), findsNothing);
      await tester.tap(find.byType(KairoButton));
      expect(taps, 0);
      await tester.pumpWidget(const SizedBox());
    });
  });

  test('no platform spinner is left in lib/', () {
    final offenders = Directory('lib')
        .listSync(recursive: true)
        .whereType<File>()
        .where((f) => f.path.endsWith('.dart'))
        .where((f) => !f.path.contains('kairo_loader'))
        .where((f) {
          final s = f.readAsStringSync();
          return s.contains('CupertinoActivityIndicator') ||
              s.contains('CircularProgressIndicator');
        })
        .map((f) => f.path)
        .toList();
    expect(offenders, isEmpty, reason: 'Use KairoLoader instead.');
  });
}
