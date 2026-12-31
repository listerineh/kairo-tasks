import 'package:bloc_test/bloc_test.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:kairotasks/features/safety/domain/entities/report.dart';
import 'package:kairotasks/features/safety/presentation/cubit/blocked_people_cubit.dart';
import 'package:kairotasks/features/safety/presentation/cubit/report_cubit.dart';
import 'package:kairotasks/features/safety/presentation/pages/blocked_people_page.dart';
import 'package:kairotasks/features/safety/presentation/widgets/report_sheet.dart';
import 'package:kairotasks/features/social/domain/entities/person.dart';
import 'package:mocktail/mocktail.dart';

import '../helpers/golden.dart';

class MockReportCubit extends MockCubit<ReportState> implements ReportCubit {}

class MockBlockedPeopleCubit extends MockCubit<BlockedPeopleState>
    implements BlockedPeopleCubit {}

void main() {
  goldenTest(
    'report_sheet',
    size: const Size(390, 640),
    builder: (context) {
      final cubit = MockReportCubit();
      when(() => cubit.target).thenReturn(
        const ReportTarget(
          kind: ReportKind.activity,
          id: 'a1',
          personName: 'Leo',
        ),
      );
      when(
        () => cubit.state,
      ).thenReturn(const ReportState(reason: ReportReason.other, block: true));
      return BlocProvider<ReportCubit>.value(
        value: cubit,
        child: Scaffold(body: ReportSheet(controller: ScrollController())),
      );
    },
  );

  Widget blocked(List<Person> people) {
    final cubit = MockBlockedPeopleCubit();
    when(() => cubit.state).thenReturn(
      BlockedPeopleState(status: BlockedPeopleStatus.ready, people: people),
    );
    return BlocProvider<BlockedPeopleCubit>.value(
      value: cubit,
      child: const BlockedPeoplePage(),
    );
  }

  goldenTest(
    'blocked_people',
    size: const Size(390, 420),
    builder: (_) => blocked(const [
      Person(id: 'leo', displayName: 'Leo', username: 'leo'),
      Person(
        id: 'ana',
        displayName: 'Ana María Rodríguez',
        username: 'anamariarodriguez',
      ),
    ]),
  );

  goldenTest(
    'blocked_people_empty',
    size: const Size(390, 420),
    builder: (_) => blocked(const []),
  );
}
