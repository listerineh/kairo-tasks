import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// A key written twice keeps only its last text, so a screen quietly shows
/// another screen's words.
void main() {
  for (final language in ['en', 'es']) {
    test('no text key is repeated in $language', () {
      final lines = File('lib/l10n/app_$language.arb').readAsLinesSync();
      final seen = <String>{};
      final repeated = [
        for (final line in lines)
          if (RegExp('^  "([^"]+)":').firstMatch(line)?.group(1)
              case final key? when !seen.add(key))
            key,
      ];
      expect(repeated, isEmpty);
    });
  }
}
