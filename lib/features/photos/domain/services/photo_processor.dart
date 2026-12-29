import '../entities/task_photo.dart';

/// Turns a camera file into a [ProcessedPhoto]: at most about 1280 px on
/// the long side, JPEG quality 75, a 320 px thumbnail, and no EXIF or GPS
/// metadata.
// An interface so tests can fake the native codec.
// ignore: one_member_abstracts
abstract class PhotoProcessor {
  Future<ProcessedPhoto> process(String sourcePath);
}

/// The camera, behind an interface so the flow is testable.
// ignore: one_member_abstracts
abstract class PhotoCapture {
  /// A path to the photo taken, or null when the camera was cancelled.
  /// Throws [CameraDenied] when the user refused camera access.
  Future<String?> takePhoto();
}

class CameraDenied implements Exception {
  const CameraDenied();
}
