import 'dart:typed_data';

import 'package:cross_file/cross_file.dart';
import 'package:desktop_drop/desktop_drop.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lottieprobe/src/viewer/data/animation_file_service.dart';

void main() {
  group('DesktopAnimationFileService', () {
    test('returns the file selected by the picker', () async {
      final file = XFile.fromData(
        Uint8List.fromList(const [1, 2, 3]),
        name: 'animation.json',
      );
      final service = DesktopAnimationFileService(picker: () async => file);

      expect(await service.pickAnimation(), same(file));
    });

    test('returns null when the picker is cancelled', () async {
      final service = DesktopAnimationFileService(picker: () async => null);

      expect(await service.pickAnimation(), isNull);
    });

    test('reads file length and exact bytes', () async {
      final bytes = Uint8List.fromList(const [10, 20, 30, 40]);
      final file = XFile.fromData(bytes, name: 'animation.lottie');
      final service = DesktopAnimationFileService(picker: () async => file);

      expect(await service.length(file), bytes.length);
      expect(await service.readBytes(file), orderedEquals(bytes));
    });

    test(
      'balances macOS security-scoped access around a dropped file',
      () async {
        final calls = <String>[];
        final file = DropItemFile.fromData(
          Uint8List.fromList(const [1]),
          path: '/tmp/animation.json',
        )..extraAppleBookmark = Uint8List.fromList(const [7, 8, 9]);
        final service = DesktopAnimationFileService(
          picker: () async => null,
          startAccess: (bookmark) async {
            calls.add('start:${bookmark.length}');
            return true;
          },
          stopAccess: (bookmark) async {
            calls.add('stop:${bookmark.length}');
            return true;
          },
        );

        final result = await service.withReadAccess(file, () async {
          calls.add('read');
          return 42;
        });

        expect(result, 42);
        expect(calls, ['start:3', 'read', 'stop:3']);
      },
    );

    test('stops security-scoped access when the read fails', () async {
      var stopped = false;
      final file = DropItemFile.fromData(
        Uint8List.fromList(const [1]),
        path: '/tmp/animation.json',
      )..extraAppleBookmark = Uint8List.fromList(const [1]);
      final service = DesktopAnimationFileService(
        picker: () async => null,
        startAccess: (_) async => true,
        stopAccess: (_) async {
          stopped = true;
          return true;
        },
      );

      await expectLater(
        service.withReadAccess<void>(
          file,
          () async => throw StateError('read'),
        ),
        throwsStateError,
      );
      expect(stopped, isTrue);
    });
  });
}
