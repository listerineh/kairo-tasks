import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/services.dart';
import 'package:flutter_image_compress/flutter_image_compress.dart';
import 'package:image_picker/image_picker.dart';
import 'package:injectable/injectable.dart';

import '../../domain/entities/task_photo.dart';
import '../../domain/services/photo_processor.dart';

/// Longest side of a kept photo and of its thumbnail, in pixels.
const photoMaxSide = 1280;
const photoThumbSide = 320;

/// The system camera. It already bounds the photo to [photoMaxSide].
@LazySingleton(as: PhotoCapture)
class ImagePickerCapture implements PhotoCapture {
  @override
  Future<String?> takePhoto() async {
    try {
      final file = await ImagePicker().pickImage(
        source: ImageSource.camera,
        maxWidth: photoMaxSide.toDouble(),
        maxHeight: photoMaxSide.toDouble(),
        requestFullMetadata: false,
      );
      return file?.path;
    } on PlatformException catch (e) {
      if (e.code == 'camera_access_denied') throw const CameraDenied();
      rethrow;
    }
  }
}

/// Re-encodes natively with flutter_image_compress: JPEG, quality 75,
/// rotated upright and without EXIF (so no GPS, device or time tags).
@LazySingleton(as: PhotoProcessor)
class NativePhotoProcessor implements PhotoProcessor {
  @override
  Future<ProcessedPhoto> process(String sourcePath) async {
    final source = await FlutterImageCompress.compressWithFile(
      sourcePath,
      // The camera bounded the long side already; this keeps its size
      // (the plugin scales the short side down to this, never up).
      minWidth: photoMaxSide,
      minHeight: photoMaxSide,
      quality: 100,
    );
    if (source == null) throw StateError('Could not read the photo');
    var (width, height) = await _size(source);
    final long = math.max(width, height);
    final short = math.min(width, height);
    // Scale the short side so the long one fits photoMaxSide.
    final fullShort = long > photoMaxSide
        ? (short * photoMaxSide / long).round()
        : short;
    final full = await FlutterImageCompress.compressWithList(
      source,
      minWidth: fullShort,
      minHeight: fullShort,
      quality: 75,
    );
    (width, height) = await _size(full);
    final thumbShort = math.max(
      1,
      (math.min(width, height) * photoThumbSide / math.max(width, height))
          .round(),
    );
    final thumb = await FlutterImageCompress.compressWithList(
      full,
      minWidth: thumbShort,
      minHeight: thumbShort,
      quality: 70,
    );
    return ProcessedPhoto(
      full: full,
      thumb: thumb,
      width: width,
      height: height,
    );
  }

  static Future<(int, int)> _size(Uint8List bytes) async {
    final buffer = await ui.ImmutableBuffer.fromUint8List(bytes);
    final descriptor = await ui.ImageDescriptor.encoded(buffer);
    final size = (descriptor.width, descriptor.height);
    descriptor.dispose();
    buffer.dispose();
    return size;
  }
}
