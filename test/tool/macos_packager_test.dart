import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import '../../tool/src/command_executor.dart';
import '../../tool/src/package_context.dart';
import '../../tool/src/package_models.dart';
import '../../tool/src/packagers/macos_packager.dart';
import 'helpers/fake_command_executor.dart';

void main() {
  late Directory root;
  late List<String> logs;

  setUp(() {
    root = Directory.systemTemp.createTempSync('lottieprobe_macos_test_');
    logs = [];
  });

  tearDown(() {
    if (root.existsSync()) root.deleteSync(recursive: true);
  });

  test('declares native macOS prerequisites', () {
    expect(MacosPackager().prerequisites, [
      'flutter',
      'ditto',
      'ln',
      'hdiutil',
    ]);
  });

  test('builds, copies, creates, verifies, and cleans a DMG', () async {
    final windowsSentinel = _sentinel(root, 'windows');
    final linuxSentinel = _sentinel(root, 'linux');
    final commands = FakeCommandExecutor(onRun: _successfulMacosCommand);
    final context = PackageContext(
      projectRoot: root,
      commands: commands,
      log: logs.add,
    );

    final artifacts = await MacosPackager().package(
      context,
      const AppVersion(artifact: '1.0.0+1', msix: '1.0.0.1'),
    );

    final sourceApp = _path(
      root.path,
      'build',
      'macos',
      'Build',
      'Products',
      'Release',
      'LottieProbe.app',
    );
    final output = _path(root.path, 'dist', 'macos');
    final stage = _path(root.path, 'build', 'release_package', 'macos');
    final outputApp = _path(output, 'LottieProbe.app');
    final dmg = _path(output, 'LottieProbe-1.0.0+1-macos.dmg');
    expect(commands.invocations.map(_signature), [
      'flutter|build|macos|--release',
      'ditto|$sourceApp|$outputApp',
      'ditto|$sourceApp|${_path(stage, 'LottieProbe.app')}',
      'ln|-s|/Applications|${_path(stage, 'Applications')}',
      'hdiutil|create|-volname|LottieProbe|-srcfolder|$stage|-ov|-format|UDZO|$dmg',
      'hdiutil|verify|$dmg',
    ]);
    expect(artifacts, [outputApp, dmg]);
    expect(Directory(outputApp).existsSync(), isTrue);
    expect(File(dmg).existsSync(), isTrue);
    expect(Directory(stage).existsSync(), isFalse);
    expect(windowsSentinel.readAsStringSync(), 'keep');
    expect(linuxSentinel.readAsStringSync(), 'keep');
  });

  test('requires the Flutter release application', () async {
    final context = PackageContext(
      projectRoot: root,
      commands: FakeCommandExecutor(),
      log: logs.add,
    );

    await expectLater(
      MacosPackager().package(
        context,
        const AppVersion(artifact: '1.0.0+1', msix: '1.0.0.1'),
      ),
      throwsA(
        isA<PackageFailure>().having(
          (error) => error.message,
          'message',
          contains('LottieProbe.app'),
        ),
      ),
    );
  });

  test('removes staging after DMG creation fails', () async {
    final commands = FakeCommandExecutor(
      onRun: (invocation) async {
        final success = await _successfulMacosCommand(invocation);
        if (invocation.executable == 'hdiutil' &&
            invocation.arguments.first == 'create') {
          return const CommandResult(exitCode: 2, stderr: 'image failed');
        }
        return success;
      },
    );
    final context = PackageContext(
      projectRoot: root,
      commands: commands,
      log: logs.add,
    );

    await expectLater(
      MacosPackager().package(
        context,
        const AppVersion(artifact: '1.0.0+1', msix: '1.0.0.1'),
      ),
      throwsA(isA<PackageFailure>()),
    );

    expect(
      Directory(
        _path(root.path, 'build', 'release_package', 'macos'),
      ).existsSync(),
      isFalse,
    );
  });

  test('requires the expected DMG artifact', () async {
    final commands = FakeCommandExecutor(
      onRun: (invocation) async {
        if (invocation.executable == 'hdiutil') {
          return const CommandResult(exitCode: 0);
        }
        return _successfulMacosCommand(invocation);
      },
    );
    final context = PackageContext(
      projectRoot: root,
      commands: commands,
      log: logs.add,
    );

    await expectLater(
      MacosPackager().package(
        context,
        const AppVersion(artifact: '1.0.0+1', msix: '1.0.0.1'),
      ),
      throwsA(
        isA<PackageFailure>().having(
          (error) => error.message,
          'message',
          contains('LottieProbe-1.0.0+1-macos.dmg'),
        ),
      ),
    );
  });
}

Future<CommandResult> _successfulMacosCommand(
  CommandInvocation invocation,
) async {
  switch (invocation.executable) {
    case 'flutter':
      Directory(
        _path(
          invocation.workingDirectory,
          'build',
          'macos',
          'Build',
          'Products',
          'Release',
          'LottieProbe.app',
        ),
      ).createSync(recursive: true);
    case 'ditto':
      Directory(invocation.arguments.last).createSync(recursive: true);
    case 'ln':
      Link(invocation.arguments.last).createSync('/Applications');
    case 'hdiutil':
      if (invocation.arguments.first == 'create') {
        File(invocation.arguments.last).createSync(recursive: true);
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
