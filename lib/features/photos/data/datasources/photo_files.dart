import 'dart:io';

import 'package:injectable/injectable.dart';
import 'package:path_provider/path_provider.dart';

/// This device's copies of photos, under the app's documents folder in
/// `photos/`. Survives restarts; removed with the photo or the task.
abstract class PhotoFiles {
  /// Writes [bytes] as `<name>.jpg` and returns its absolute path.
  Future<String> write(String name, List<int> bytes);

  Future<List<int>?> read(String path);

  Future<bool> exists(String path);

  Future<void> delete(String? path);
}

@LazySingleton(as: PhotoFiles)
class DocumentsPhotoFiles implements PhotoFiles {
  Directory? _dir;

  Future<Directory> _folder() async {
    if (_dir case final dir?) return dir;
    final docs = await getApplicationDocumentsDirectory();
    final dir = Directory('${docs.path}/photos');
    await dir.create(recursive: true);
    return _dir = dir;
  }

  @override
  Future<String> write(String name, List<int> bytes) async {
    final file = File('${(await _folder()).path}/$name.jpg');
    await file.writeAsBytes(bytes, flush: true);
    return file.path;
  }

  @override
  Future<List<int>?> read(String path) async {
    final file = File(path);
    return file.existsSync() ? file.readAsBytes() : null;
  }

  @override
  Future<bool> exists(String path) async => File(path).existsSync();

  @override
  Future<void> delete(String? path) async {
    if (path == null) return;
    final file = File(path);
    if (file.existsSync()) await file.delete();
  }
}
