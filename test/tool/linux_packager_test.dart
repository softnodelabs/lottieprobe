import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import '../../tool/src/command_executor.dart';
import '../../tool/src/package_context.dart';
import '../../tool/src/package_models.dart';
import '../../tool/src/packagers/linux_packager.dart';
import 'helpers/fake_command_executor.dart';

void main() {
  late Directory root;
  late List<String> logs;

  setUp(() {
    root = Directory.systemTemp.createTempSync('lottieprobe_linux_test_');
    logs = [];
  });

  tearDown(() {
    if (root.existsSync()) root.deleteSync(recursive: true);
  });

  test('normalizes supported Linux architectures', () {
    expect(normalizeLinuxArchitecture('x86_64\n'), 'x64');
    expect(normalizeLinuxArchitecture('AMD64'), 'x64');
    expect(normalizeLinuxArchitecture('aarch64'), 'arm64');
    expect(normalizeLinuxArchitecture('ARM64\n'), 'arm64');
  });

  test('rejects unsupported Linux architectures', () {
    expect(
      () => normalizeLinuxArchitecture('riscv64'),
      throwsA(
        isA<PackageFailure>().having(
          (error) => error.message,
          'message',
          'Unsupported Linux architecture "riscv64".',
        ),
      ),
    );
  });

  test('declares Flutter and native archive prerequisites', () {
    expect(LinuxPackager().prerequisites, ['flutter', 'uname', 'cp', 'tar']);
  });

  test(
    'packages the complete x64 bundle under one top-level directory',
    () async {
      final macosSentinel = _sentinel(root, 'macos');
      final windowsSentinel = _sentinel(root, 'windows');
      final commands = FakeCommandExecutor(onRun: _successfulLinuxCommand);
      final context = PackageContext(
        projectRoot: root,
        commands: commands,
        log: logs.add,
      );

      final artifacts = await LinuxPackager().package(
        context,
        const AppVersion(artifact: '1.0.0+1', msix: '1.0.0.1'),
      );

      final bundle = _path(
        root.path,
        'build',
        'linux',
        'x64',
        'release',
        'bundle',
      );
      final output = _path(root.path, 'dist', 'linux');
      final stage = _path(root.path, 'build', 'release_package', 'linux');
      final archive = _path(output, 'LottieProbe-1.0.0+1-linux-x64.tar.gz');
      expect(commands.invocations.map(_signature), [
        'uname|-m',
        'flutter|build|linux|--release',
        'cp|-a|${_path(bundle, '.')}|${_path(stage, 'LottieProbe')}',
        'tar|-czf|$archive|-C|$stage|LottieProbe',
        'tar|-tzf|$archive',
      ]);
      expect(artifacts, [archive]);
      expect(File(archive).existsSync(), isTrue);
      expect(Directory(stage).existsSync(), isFalse);
      expect(macosSentinel.readAsStringSync(), 'keep');
      expect(windowsSentinel.readAsStringSync(), 'keep');
    },
  );

  test('rejects architecture before Flutter runs', () async {
    final commands = FakeCommandExecutor(
      onRun: (_) => const CommandResult(exitCode: 0, stdout: 'riscv64\n'),
    );
    final context = PackageContext(
      projectRoot: root,
      commands: commands,
      log: logs.add,
    );

    await expectLater(
      LinuxPackager().package(
        context,
        const AppVersion(artifact: '1.0.0+1', msix: '1.0.0.1'),
      ),
      throwsA(isA<PackageFailure>()),
    );

    expect(commands.invocations.map((item) => item.executable), ['uname']);
  });

  test('requires the executable entry in the archive listing', () async {
    final commands = FakeCommandExecutor(
      onRun: (invocation) async {
        final result = await _successfulLinuxCommand(invocation);
        if (invocation.executable == 'tar' &&
            invocation.arguments.first == '-tzf') {
          return const CommandResult(
            exitCode: 0,
            stdout: 'LottieProbe/data/flutter_assets/\n',
          );
        }
        return result;
      },
    );
    final context = PackageContext(
      projectRoot: root,
      commands: commands,
      log: logs.add,
    );

    await expectLater(
      LinuxPackager().package(
        context,
        const AppVersion(artifact: '1.0.0+1', msix: '1.0.0.1'),
      ),
      throwsA(
        isA<PackageFailure>().having(
          (error) => error.message,
          'message',
          'Linux archive is missing LottieProbe/lottieprobe.',
        ),
      ),
    );

    expect(
      Directory(
        _path(root.path, 'build', 'release_package', 'linux'),
      ).existsSync(),
      isFalse,
    );
  });

  test('removes staging when archive creation fails', () async {
    final commands = FakeCommandExecutor(
      onRun: (invocation) async {
        final result = await _successfulLinuxCommand(invocation);
        if (invocation.executable == 'tar' &&
            invocation.arguments.first == '-czf') {
          return const CommandResult(exitCode: 3, stderr: 'tar failed');
        }
        return result;
      },
    );
    final context = PackageContext(
      projectRoot: root,
      commands: commands,
      log: logs.add,
    );

    await expectLater(
      LinuxPackager().package(
        context,
        const AppVersion(artifact: '1.0.0+1', msix: '1.0.0.1'),
      ),
      throwsA(isA<PackageFailure>()),
    );

    expect(
      Directory(
        _path(root.path, 'build', 'release_package', 'linux'),
      ).existsSync(),
      isFalse,
    );
  });
}

Future<CommandResult> _successfulLinuxCommand(
  CommandInvocation invocation,
) async {
  if (invocation.executable == 'uname') {
    return const CommandResult(exitCode: 0, stdout: 'x86_64\n');
  }
  if (invocation.executable == 'flutter') {
    File(
      _path(
        invocation.workingDirectory,
        'build',
        'linux',
        'x64',
        'release',
        'bundle',
        'lottieprobe',
      ),
    ).createSync(recursive: true);
  }
  if (invocation.executable == 'cp') {
    File(
      _path(invocation.arguments.last, 'lottieprobe'),
    ).createSync(recursive: true);
  }
  if (invocation.executable == 'tar') {
    if (invocation.arguments.first == '-czf') {
      File(invocation.arguments[1]).createSync(recursive: true);
    } else {
      return const CommandResult(
        exitCode: 0,
        stdout: 'LottieProbe/\nLottieProbe/lottieprobe\n',
      );
    }
  }
  return const CommandResult(exitCode: 0);
}

File _sentinel(Directory root, String platform) {
  final file = File(_path(root.path, 'dist', platform, 'keep'))
    ..createSync(recursive: true);
  file.writeAsStringSync('keep');
  return file;
}

String _signature(CommandInvocation invocation) =>
    [invocation.executable, ...invocation.arguments].join('|');

String _path(
  String first,
  String second, [
  String? third,
  String? fourth,
  String? fifth,
  String? sixth,
  String? seventh,
  String? eighth,
]) => [
  first,
  second,
  third,
  fourth,
  fifth,
  sixth,
  seventh,
  eighth,
].whereType<String>().join(Platform.pathSeparator);
