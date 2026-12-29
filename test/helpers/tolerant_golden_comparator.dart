import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';

/// Golden comparator that accepts up to [tolerance] of differing pixels.
///
/// Text and blurred shadows rasterize with tiny antialiasing differences
/// between machines (a CI runner against the Mac that recorded the goldens):
/// up to 0.02% of pixels. A real UI change moves far more than [tolerance].
class TolerantGoldenComparator extends LocalFileComparator {
  TolerantGoldenComparator(super.testFile, {this.tolerance = 0.001});

  /// Fraction of pixels (0–1) allowed to differ.
  final double tolerance;

  @override
  Future<bool> compare(Uint8List imageBytes, Uri golden) async {
    final result = await GoldenFileComparator.compareLists(
      imageBytes,
      await getGoldenBytes(golden),
    );
    if (result.passed || result.diffPercent <= tolerance) {
      result.dispose();
      return true;
    }
    final error = await generateFailureOutput(result, golden, basedir);
    result.dispose();
    throw FlutterError(error);
  }
}

/// Swaps the default comparator for a [TolerantGoldenComparator] rooted at
/// the same test file, so golden paths keep resolving next to each test.
void useTolerantGoldens() {
  final current = goldenFileComparator;
  if (current is LocalFileComparator) {
    goldenFileComparator = TolerantGoldenComparator(
      current.basedir.resolve('_'),
    );
  }
}
