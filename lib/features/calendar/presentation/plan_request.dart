import 'package:equatable/equatable.dart';
import 'package:flutter/widgets.dart';
import 'package:go_router/go_router.dart';

import '../../tasks/domain/task_filter.dart';

/// What a link to Planear asked for: `/calendar?view=list&show=someday`.
///
/// [nonce] comes from the navigation's `extra`, so tapping the same link
/// twice still switches back to that segment, while a plain rebuild of the
/// route (same request) leaves the user's own choice alone.
class PlanRequest extends Equatable {
  const PlanRequest({
    required this.list,
    this.segment = TasksSegment.all,
    this.nonce,
  });

  /// Reads `view`, `show` and the `extra` nonce from a route.
  factory PlanRequest.fromState(GoRouterState state) {
    final query = state.uri.queryParameters;
    final extra = state.extra;
    return PlanRequest(
      list: query['view'] == 'list',
      segment: TasksSegment.fromQuery(query['show']),
      nonce: extra is int ? extra : null,
    );
  }

  final bool list;
  final TasksSegment segment;
  final int? nonce;

  @override
  List<Object?> get props => [list, segment, nonce];
}

/// The location of Planear → Lista on [segment].
String planListLocation([TasksSegment segment = TasksSegment.all]) =>
    '/calendar?view=list&show=${segment.name}';

/// Opens Planear → Lista on [segment], from any tab.
void openPlanList(
  BuildContext context, [
  TasksSegment segment = TasksSegment.all,
]) => context.go(
  planListLocation(segment),
  extra: DateTime.now().microsecondsSinceEpoch,
);
