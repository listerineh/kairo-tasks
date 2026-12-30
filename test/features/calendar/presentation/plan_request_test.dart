import 'package:flutter_test/flutter_test.dart';
import 'package:kairotasks/features/calendar/presentation/plan_request.dart';
import 'package:kairotasks/features/tasks/domain/task_filter.dart';

void main() {
  test('Lista links carry the segment by name', () {
    expect(planListLocation(), '/calendar?view=list&show=all');
    expect(
      planListLocation(TasksSegment.someday),
      '/calendar?view=list&show=someday',
    );
    for (final segment in TasksSegment.values) {
      expect(TasksSegment.fromQuery(segment.name), segment);
    }
  });

  test('the same link tapped again is a new request', () {
    const first = PlanRequest(
      list: true,
      segment: TasksSegment.someday,
      nonce: 1,
    );
    const again = PlanRequest(
      list: true,
      segment: TasksSegment.someday,
      nonce: 2,
    );
    const rebuilt = PlanRequest(
      list: true,
      segment: TasksSegment.someday,
      nonce: 1,
    );
    expect(first == again, isFalse);
    expect(first, rebuilt);
  });
}
