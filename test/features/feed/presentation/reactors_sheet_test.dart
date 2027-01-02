import 'package:bloc_test/bloc_test.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kairotasks/app/theme/app_theme.dart';
import 'package:kairotasks/features/feed/domain/entities/feed_item.dart';
import 'package:kairotasks/features/feed/domain/entities/reaction.dart';
import 'package:kairotasks/features/feed/presentation/cubit/reactors_cubit.dart';
import 'package:kairotasks/features/feed/presentation/widgets/reactors_sheet.dart';
import 'package:kairotasks/generated/app_localizations.dart';
import 'package:mocktail/mocktail.dart';

class _MockReactorsCubit extends MockCubit<ReactorsState>
    implements ReactorsCubit {}

void main() {
  testWidgets('a person opens their profile; I do not open mine', (
    tester,
  ) async {
    final cubit = _MockReactorsCubit();
    when(() => cubit.state).thenReturn(
      const ReactorsState(
        reactors: Reactors([
          Reactor(
            FeedActor(id: 'me', displayName: 'Sebas', isMe: true),
            ReactionKind.power,
          ),
          Reactor(
            FeedActor(id: 'ana', displayName: 'Ana Torres'),
            ReactionKind.paw,
          ),
        ]),
      ),
    );
    final opened = <String>[];
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        locale: const Locale('en'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Scaffold(
          body: BlocProvider<ReactorsCubit>.value(
            value: cubit,
            child: ReactorsSheet(
              target: const ActivityTarget('1'),
              onPerson: opened.add,
            ),
          ),
        ),
      ),
    );

    final row = tester.getSemantics(find.text('Ana Torres')).getSemanticsData();
    expect(row.label, startsWith('Ana Torres'));
    expect(row.flagsCollection.isButton, isTrue);

    await tester.tap(find.text('You'));
    await tester.tap(find.text('Ana Torres'));
    await tester.pumpAndSettle();
    expect(opened, ['ana']);
  });
}
