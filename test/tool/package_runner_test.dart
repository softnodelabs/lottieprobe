import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import '../../tool/src/command_executor.dart';
import '../../tool/src/package_context.dart';
import '../../tool/src/package_models.dart';
import '../../tool/src/package_runner.dart';
import '../../tool/src/platform_packager.dart';
import 'helpers/fake_command_executor.dart';

void main() {
  late Directory root;
  late List<String> logs;

  setUp(() {
    root = Directory.systemTemp.createTempSync('lottieprobe_package_test_');
    logs = [];
  });

  tearDown(() {
    if (root.existsSync()) root.deleteSync(recursive: true);
  });

  group('PackageContext', () {
    test('reports the exact missing tool and installation hint', () async {
      final context = _context(root, FakeCommandExecutor(), logs);

      await expectLater(
        context.requireTools(const [
          'flutter',
        ], installationHint: 'Install Flutter.'),
        throwsA(
          isA<PackageFailure>().having(
            (error) => error.message,
            'message',
            'Required executable "flutter" was not found on PATH. '
                'Install Flutter.',
          ),
        ),
      );
    });

    test('reports command exit code and stderr', () async {
      final commands = FakeCommandExecutor(
        onRun: (_) =>
            const CommandResult(exitCode: 7, stderr: 'packaging exploded'),
      );
      final context = _context(root, commands, logs);

      await expectLater(
        context.run('packager', const ['create']),
        throwsA(
          isA<PackageFailure>().having(
            (error) => error.message,
            'message',
            contains('packager failed with exit code 7: packaging exploded'),
          ),
        ),
      );
    });

    test('wraps process exceptions', () async {
      final commands = FakeCommandExecutor(
        onRun: (_) => throw const ProcessException('packager', ['create']),
      );
      final context = _context(root, commands, logs);

      await expectLater(
        context.run('packager', const ['create']),
        throwsA(
          isA<PackageFailure>().having(
            (error) => error.message,
            'message',
            contains('Could not start packager'),
          ),
        ),
      );
    });

    test('resets only the supplied platform directory', () async {
      final macos = Directory(_join(root.path, 'dist', 'macos'))
        ..createSync(recursive: true);
      File(_join(macos.path, 'stale')).writeAsStringSync('stale');
      final windowsSentinel = File(_join(root.path, 'dist', 'windows', 'keep'))
        ..createSync(recursive: true);
      windowsSentinel.writeAsStringSync('keep');
      final linuxSentinel = File(_join(root.path, 'dist', 'linux', 'keep'))
        ..createSync(recursive: true);
      linuxSentinel.writeAsStringSync('keep');
      final context = _context(root, FakeCommandExecutor(), logs);

      await context.resetDirectory(macos);

      expect(macos.existsSync(), isTrue);
      expect(macos.listSync(), isEmpty);
      expect(windowsSentinel.readAsStringSync(), 'keep');
      expect(linuxSentinel.readAsStringSync(), 'keep');
    });

    test('logs readable quoting without changing arguments', () async {
      final commands = FakeCommandExecutor();
      final context = _context(root, commands, logs);

      await context.run('tool', const ['plain', 'two words']);

      expect(logs, ['> tool plain "two words"']);
      expect(commands.invocations.single.arguments, ['plain', 'two words']);
    });
  });

  group('PackageRunner', () {
    test('uses the current host when no target is supplied', () async {
      _writePubspec(root);
      final packager = RecordingPackager(PackageTarget.macos);
      final commands = FakeCommandExecutor(availableTools: {'flutter'});
      final runner = _runner(root, commands, logs, 'macos', [packager]);

      final artifacts = await runner.package(const []);

      expect(artifacts, ['macos-artifact']);
      expect(packager.receivedVersion?.artifact, '1.0.0+1');
      expect(packager.receivedVersion?.msix, '1.0.0.1');
    });

    test('uses a matching explicit target', () async {
      _writePubspec(root);
      final packager = RecordingPackager(PackageTarget.windows);
      final commands = FakeCommandExecutor(availableTools: {'flutter'});
      final runner = _runner(root, commands, logs, 'windows', [packager]);

      await runner.package(const ['windows']);

      expect(packager.callCount, 1);
    });

    test('rejects extra arguments before checking tools', () async {
      final packager = RecordingPackager(PackageTarget.macos);
      final commands = FakeCommandExecutor();
      final runner = _runner(root, commands, logs, 'macos', [packager]);

      await expectLater(
        runner.package(const ['macos', 'extra']),
        throwsA(isA<PackageFailure>()),
      );

      expect(commands.availabilityChecks, isEmpty);
      expect(packager.callCount, 0);
    });

    test('rejects unsupported hosts and targets before commands run', () async {
      final commands = FakeCommandExecutor();
      final packager = RecordingPackager(PackageTarget.macos);

      await expectLater(
        _runner(root, commands, logs, 'freebsd', [packager]).package(const []),
        throwsA(isA<PackageFailure>()),
      );
      await expectLater(
        _runner(root, commands, logs, 'macos', [
          packager,
        ]).package(const ['android']),
        throwsA(isA<PackageFailure>()),
      );

      expect(commands.invocations, isEmpty);
      expect(commands.availabilityChecks, isEmpty);
    });

    test('rejects host mismatch before commands run', () async {
      final commands = FakeCommandExecutor();
      final runner = _runner(root, commands, logs, 'macos', [
        RecordingPackager(PackageTarget.windows),
      ]);

      await expectLater(
        runner.package(const ['windows']),
        throwsA(
          isA<PackageFailure>().having(
            (error) => error.message,
            'message',
            'Cannot package windows on macos.',
          ),
        ),
      );

      expect(commands.invocations, isEmpty);
      expect(commands.availabilityChecks, isEmpty);
    });

    test('checks every prerequisite before invoking the packager', () async {
      _writePubspec(root);
      final packager = RecordingPackager(
        PackageTarget.linux,
        prerequisites: const ['flutter', 'tar'],
      );
      final commands = FakeCommandExecutor(availableTools: {'flutter'});
      final runner = _runner(root, commands, logs, 'linux', [packager]);

      await expectLater(
        runner.package(const []),
        throwsA(isA<PackageFailure>()),
      );

      expect(commands.availabilityChecks, ['flutter', 'tar']);
      expect(packager.callCount, 0);
    });

    test(
      'requires a valid root pubspec before invoking the packager',
      () async {
        final commands = FakeCommandExecutor(availableTools: {'flutter'});
        final packager = RecordingPackager(PackageTarget.macos);
        final runner = _runner(root, commands, logs, 'macos', [packager]);

        await expectLater(
          runner.package(const []),
          throwsA(isA<PackageFailure>()),
        );
        File(
          _join(root.path, 'pubspec.yaml'),
        ).writeAsStringSync('name: lottieprobe\n');
        await expectLater(
          runner.package(const []),
          throwsA(isA<PackageFailure>()),
        );

        expect(packager.callCount, 0);
      },
    );

    test('invokes only the selected strategy', () async {
      _writePubspec(root);
      final macos = RecordingPackager(PackageTarget.macos);
      final windows = RecordingPackager(PackageTarget.windows);
      final linux = RecordingPackager(PackageTarget.linux);
      final commands = FakeCommandExecutor(availableTools: {'flutter'});
      final runner = _runner(root, commands, logs, 'linux', [
        macos,
        windows,
        linux,
      ]);

      await runner.package(const []);

      expect(macos.callCount, 0);
      expect(windows.callCount, 0);
      expect(linux.callCount, 1);
    });
  });
}

PackageContext _context(
  Directory root,
  CommandExecutor commands,
  List<String> logs,
) => PackageContext(projectRoot: root, commands: commands, log: logs.add);

PackageRunner _runner(
  Directory root,
  CommandExecutor commands,
  List<String> logs,
  String host,
  List<RecordingPackager> packagers,
) => PackageRunner(
  context: _context(root, commands, logs),
  hostPlatform: host,
  packagers: {for (final packager in packagers) packager.target: packager},
);

void _writePubspec(Directory root) {
  File(
    _join(root.path, 'pubspec.yaml'),
  ).writeAsStringSync('name: lottieprobe\nversion: 1.0.0+1\n');
}

String _join(String first, String second, [String? third, String? fourth]) => [
  first,
  second,
  third,
  fourth,
].whereType<String>().join(Platform.pathSeparator);

final class RecordingPackager implements PlatformPackager {
  RecordingPackager(this.target, {this.prerequisites = const ['flutter']});

  @override
  final PackageTarget target;

  @override
  final Iterable<String> prerequisites;

  @override
  String get missingToolInstallationHint => 'Install test tools.';

  int callCount = 0;
  AppVersion? receivedVersion;

  @override
  Future<List<String>> package(
    PackageContext context,
    AppVersion version,
  ) async {
    callCount++;
    receivedVersion = version;
    return ['${target.cliName}-artifact'];
  }
}
