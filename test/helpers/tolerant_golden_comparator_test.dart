import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'tolerant_golden_comparator.dart';

/// A 100x100 white PNG with the first [dark] pixels of the top row black.
Future<Uint8List> _png(int dark) async {
  final recorder = ui.PictureRecorder();
  final canvas = Canvas(recorder)
    ..drawRect(
      const Rect.fromLTWH(0, 0, 100, 100),
      Paint()..color = const Color(0xFFFFFFFF),
    );
  if (dark > 0) {
    canvas.drawRect(
      Rect.fromLTWH(0, 0, dark.toDouble(), 1),
      Paint()..color = const Color(0xFF000000),
    );
  }
  final image = await recorder.endRecording().toImage(100, 100);
  final data = await image.toByteData(format: ui.ImageByteFormat.png);
  image.dispose();
  return data!.buffer.asUint8List();
}

void main() {
  test('the suite compares goldens with the tolerant comparator', () {
    expect(goldenFileComparator, isA<TolerantGoldenComparator>());
  });

  testWidgets('accepts antialiasing noise, rejects a real change', (
    tester,
  ) async {
    await tester.runAsync(() async {
      final dir = Directory.systemTemp.createTempSync('golden_tolerance');
      addTearDown(() => dir.deleteSync(recursive: true));
      File('${dir.path}/g.png').writeAsBytesSync(await _png(0));
      final comparator = TolerantGoldenComparator(
        Uri.file('${dir.path}/fake_test.dart'),
      );
      final golden = Uri.parse('g.png');

      // 5 of 10,000 pixels: 0.05%, under the 0.1% tolerance.
      expect(await comparator.compare(await _png(5), golden), isTrue);
      // 50 of 10,000 pixels: 0.5%, a real change.
      await expectLater(
        comparator.compare(await _png(50), golden),
        throwsA(isA<FlutterError>()),
      );
    });
  });
}
