import 'dart:convert';
import 'dart:typed_data';

import 'package:archive/archive.dart';

String lottieJson({
  int width = 100,
  int height = 100,
  String name = 'Animation',
  int endFrame = 30,
  List<Map<String, Object?>> assets = const [],
}) => jsonEncode({
  'v': '5.12.2',
  'fr': 30,
  'ip': 0,
  'op': endFrame,
  'w': width,
  'h': height,
  'nm': name,
  'ddd': 0,
  'assets': assets,
  'layers': <Object?>[],
});

Uint8List lottieJsonBytes({
  int width = 100,
  int height = 100,
  String name = 'Animation',
  int endFrame = 30,
  List<Map<String, Object?>> assets = const [],
}) => Uint8List.fromList(
  utf8.encode(
    lottieJson(
      width: width,
      height: height,
      name: name,
      endFrame: endFrame,
      assets: assets,
    ),
  ),
);

Uint8List zipBytes(Map<String, List<int>> entries) {
  final archive = Archive();
  for (final entry in entries.entries) {
    archive.add(ArchiveFile.bytes(entry.key, entry.value));
  }
  return ZipEncoder().encodeBytes(archive);
}

Uint8List dotLottieBytes({
  required int version,
  required Map<String, Uint8List> animations,
  String? defaultAnimationId,
  Map<String, List<int>> extraEntries = const {},
  Object? manifestOverride,
}) {
  final directory = version == 1 ? 'animations' : 'a';
  final manifest =
      manifestOverride ??
      <String, Object?>{
        'version': '$version.0',
        'animations': [
          for (final id in animations.keys) {'id': id},
        ],
        if (version == 1 && defaultAnimationId != null)
          'activeAnimationId': defaultAnimationId,
        if (version == 2 && defaultAnimationId != null)
          'initial': {'animation': defaultAnimationId},
      };

  return zipBytes({
    'manifest.json': utf8.encode(jsonEncode(manifest)),
    for (final animation in animations.entries)
      '$directory/${animation.key}.json': animation.value,
    ...extraEntries,
  });
}

final transparentPixelPng = base64Decode(
  'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mNk+A8AAQUBAScY42YAAAAASUVORK5CYII=',
);
