import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import '../../tool/src/command_executor.dart';
import '../../tool/src/package_cli.dart';
import 'helpers/fake_command_executor.dart';

void main() {
  late Directory root;
  late List<String> stdoutLines;
  late List<String> stderrLines;

  setUp(() {
    root = Directory.systemTemp.createTempSync('lottieprobe_cli_test_');
    File(
      _path(root.path, 'pubspec.yaml'),
    ).writeAsStringSync('name: lottieprobe\nversion: 1.0.0+1\n');
    stdoutLines = [];
    stderrLines = [];
  });

  tearDown(() {
    if (root.existsSync()) root.deleteSync(recursive: true);
  });

  test('auto-selects the host and reports every verified artifact', () async {
    final commands = FakeCommandExecutor(
      availableTools: {'flutter', 'ditto', 'ln', 'hdiutil'},
      onRun: _successfulMacosCommand,
    );

    final result = await runPackageCli(
      const [],
      projectRoot: root,
      hostPlatform: 'macos',
      commands: commands,
      stdout: stdoutLines.add,
      stderr: stderrLines.add,
    );

    expect(result, 0);
    expect(stdoutLines.where((line) => line.startsWith('Created: ')), [
      'Created: ${_path(root.path, 'dist', 'macos', 'LottieProbe.app')}',
      'Created: ${_path(root.path, 'dist', 'macos', 'LottieProbe-1.0.0+1-macos.dmg')}',
    ]);
    expect(stderrLines, isEmpty);
  });

  test('returns usage status for invalid arguments', () async {
    final result = await runPackageCli(
      const ['macos', 'extra'],
      projectRoot: root,
      hostPlatform: 'macos',
      commands: FakeCommandExecutor(),
      stdout: stdoutLines.add,
      stderr: stderrLines.add,
    );

    expect(result, 64);
    expect(stdoutLines, isEmpty);
    expect(stderrLines.single, startsWith('Packaging failed: Usage:'));
  });

  test('returns usage status for a host mismatch', () async {
    final result = await runPackageCli(
      const ['windows'],
      projectRoot: root,
      hostPlatform: 'macos',
      commands: FakeCommandExecutor(),
      stdout: stdoutLines.add,
      stderr: stderrLines.add,
    );

    expect(result, 64);
    expect(stdoutLines, isEmpty);
    expect(stderrLines.single, contains('Cannot package windows on macos.'));
  });

  test('returns failure status for command errors', () async {
    final commands = FakeCommandExecutor(
      availableTools: {'flutter', 'ditto', 'ln', 'hdiutil'},
      onRun: (invocation) => CommandResult(
        exitCode: invocation.executable == 'flutter' ? 9 : 0,
        stderr: invocation.executable == 'flutter' ? 'build failed' : '',
      ),
    );

    final result = await runPackageCli(
      const ['macos'],
      projectRoot: root,
      hostPlatform: 'macos',
      commands: commands,
      stdout: stdoutLines.add,
      stderr: stderrLines.add,
    );

    expect(result, 1);
    expect(stdoutLines, ['> flutter build macos --release']);
    expect(stderrLines.single, contains('flutter failed with exit code 9'));
  });

  test('derives the project root from the script location', () {
    final script = File(_path(root.path, 'tool', 'package.dart'));

    expect(projectRootFromScript(script.uri).path, root.path);
  });
}

Future<CommandResult> _successfulMacosCommand(
  CommandInvocation invocation,
) async {
  if (invocation.executable == 'flutter') {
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
  } else if (invocation.executable == 'ditto') {
    Directory(invocation.arguments.last).createSync(recursive: true);
  } else if (invocation.executable == 'ln') {
    Link(invocation.arguments.last).createSync('/Applications');
  } else if (invocation.executable == 'hdiutil' &&
      invocation.arguments.first == 'create') {
    File(invocation.arguments.last).createSync(recursive: true);
  }
  return const CommandResult(exitCode: 0);
}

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
