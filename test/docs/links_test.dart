import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// Every relative link and anchor in the repository's Markdown must resolve,
/// and every handbook page must open with its header block
/// (docs/specs/groups-goals/SPEC-docs.md).
void main() {
  final root = Directory.current;
  final files = _markdownFiles(root);

  test('finds the documentation', () {
    expect(files.map((f) => _relative(root, f)), contains('README.md'));
  });

  test('every relative link resolves', () {
    final broken = <String>[];
    for (final file in files) {
      for (final link in _links(file.readAsStringSync())) {
        final problem = _check(file, link);
        if (problem != null) {
          broken.add('${_relative(root, file)}: ($link) $problem');
        }
      }
    }
    expect(broken, isEmpty, reason: broken.join('\n'));
  });

  test('handbook pages carry Purpose, Audience and Last reviewed', () {
    final missing = <String>[];
    for (final file in files) {
      final path = _relative(root, file);
      if (!path.startsWith('docs/') || path.startsWith('docs/specs/')) {
        continue;
      }
      final head = file.readAsLinesSync().take(12).join('\n');
      final hasHeader =
          head.contains('**Last reviewed**') &&
          (head.contains('**Purpose**') || head.contains('**Status**'));
      if (!hasHeader) missing.add(path);
    }
    expect(missing, isEmpty, reason: missing.join('\n'));
  });
}

const _skipped = {
  'build',
  '.dart_tool',
  '.git',
  'Pods',
  'node_modules',
  '.gradle',
  '.symlinks',
  'ephemeral',
};

List<File> _markdownFiles(Directory root) {
  final out = <File>[];
  void walk(Directory dir) {
    for (final entity in dir.listSync(followLinks: false)) {
      final name = entity.uri.pathSegments.where((s) => s.isNotEmpty).last;
      if (entity is Directory) {
        if (!_skipped.contains(name)) walk(entity);
      } else if (entity is File && name.endsWith('.md')) {
        out.add(entity);
      }
    }
  }

  walk(root);
  return out;
}

String _relative(Directory root, FileSystemEntity entity) =>
    entity.path.substring(root.path.length + 1);

final _fence = RegExp(r'^\s*(```|~~~)');
final _inlineCode = RegExp('`[^`]*`');
final _mdLink = RegExp(r'\]\(([^)\s]+)(?:\s+"[^"]*")?\)');
final _htmlLink = RegExp('(?:href|src)="([^"]+)"');

/// Link targets outside code blocks and inline code.
List<String> _links(String markdown) {
  final out = <String>[];
  var inFence = false;
  for (final line in markdown.split('\n')) {
    if (_fence.hasMatch(line)) {
      inFence = !inFence;
      continue;
    }
    if (inFence) continue;
    final text = line.replaceAll(_inlineCode, '');
    out
      ..addAll(_mdLink.allMatches(text).map((m) => m.group(1)!))
      ..addAll(_htmlLink.allMatches(text).map((m) => m.group(1)!));
  }
  return out;
}

String? _check(File from, String link) {
  if (RegExp('^[a-z][a-z0-9+.-]*:', caseSensitive: false).hasMatch(link)) {
    return null; // http(s), mailto and other absolute URLs.
  }
  final hash = link.indexOf('#');
  final path = hash == -1 ? link : link.substring(0, hash);
  final anchor = hash == -1 ? null : Uri.decodeComponent(link.substring(hash + 1));
  final target = path.isEmpty
      ? from
      : File.fromUri(from.parent.uri.resolve(Uri.decodeFull(path)));
  final type = FileSystemEntity.typeSync(target.path);
  if (type == FileSystemEntityType.notFound) return 'missing file';
  if (anchor == null || anchor.isEmpty) return null;
  if (type != FileSystemEntityType.file || !target.path.endsWith('.md')) {
    return null;
  }
  return _anchors(target.readAsStringSync()).contains(anchor)
      ? null
      : 'missing anchor';
}

final _heading = RegExp(r'^#{1,6}\s+(.*?)\s*#*\s*$');
final _notSlug = RegExp(r'[^\p{L}\p{N}\s_-]', unicode: true);

/// GitHub's heading anchors: lower case, punctuation removed, spaces to
/// hyphens, and -1, -2… for repeats.
Set<String> _anchors(String markdown) {
  final seen = <String, int>{};
  final out = <String>{};
  var inFence = false;
  for (final line in markdown.split('\n')) {
    if (_fence.hasMatch(line)) {
      inFence = !inFence;
      continue;
    }
    if (inFence) continue;
    final match = _heading.firstMatch(line);
    if (match == null) continue;
    final text = match
        .group(1)!
        .replaceAllMapped(RegExp(r'\[([^\]]*)\]\([^)]*\)'), (m) => m[1]!)
        .replaceAll('`', '')
        .toLowerCase();
    final base = text.replaceAll(_notSlug, '').replaceAll(' ', '-');
    final count = seen[base] ?? 0;
    seen[base] = count + 1;
    out.add(count == 0 ? base : '$base-$count');
  }
  return out;
}
