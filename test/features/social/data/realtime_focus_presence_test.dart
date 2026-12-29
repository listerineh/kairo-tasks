import 'package:flutter_test/flutter_test.dart';
import 'package:kairotasks/features/social/data/services/realtime_focus_presence.dart';

void main() {
  test('tracks focusing with the end in UTC', () {
    final until = DateTime.utc(2026, 12, 29, 10, 25);
    expect(RealtimeFocusPresence.payloadFor(until), {
      'state': 'focusing',
      'until': '2026-12-29T10:25:00.000Z',
    });
  });

  test('reads the latest end across devices, ignoring anything else', () {
    expect(
      RealtimeFocusPresence.untilFrom([
        {'state': 'focusing', 'until': '2026-12-29T10:25:00.000Z'},
        {'state': 'focusing', 'until': '2026-12-29T10:40:00.000Z'},
        {'state': 'idle', 'until': '2026-12-29T11:00:00.000Z'},
        {'state': 'focusing', 'until': 'garbage'},
      ]),
      DateTime.utc(2026, 12, 29, 10, 40),
    );
    expect(RealtimeFocusPresence.untilFrom([]), isNull);
  });
}
