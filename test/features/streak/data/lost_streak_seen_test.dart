import 'package:flutter_test/flutter_test.dart';
import 'package:kairotasks/features/streak/data/datasources/lost_streak_seen.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  test('a lost run is claimed once', () async {
    final seen = LostStreakSeen();
    final day = DateTime(2026, 12, 27);

    expect(await seen.claim('me', day), isTrue);
    expect(await seen.claim('me', day), isFalse);
  });

  test('a later run or another user is new again', () async {
    final seen = LostStreakSeen();
    await seen.claim('me', DateTime(2026, 12, 27));

    expect(await seen.claim('me', DateTime(2027, 1, 4)), isTrue);
    expect(await seen.claim('other', DateTime(2027, 1, 4)), isTrue);
  });
}
