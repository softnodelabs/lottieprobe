import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import '../../tool/src/command_executor.dart';
import '../../tool/src/package_context.dart';
import '../../tool/src/package_models.dart';
import '../../tool/src/packagers/windows_packager.dart';
import 'helpers/fake_command_executor.dart';

void main() {
  late Directory root;
  late List<String> logs;

  setUp(() {
    root = Directory.systemTemp.createTempSync('lottieprobe_windows_test_');
    logs = [];
  });

  tearDown(() {
    if (root.existsSync()) root.deleteSync(recursive: true);
  });

  test('declares Flutter and Dart prerequisites', () {
    expect(WindowsPackager().prerequisites, ['flutter', 'dart']);
  });

  test('builds Windows then creates the expected development MSIX', () async {
    final macosSentinel = _sentinel(root, 'macos');
    final linuxSentinel = _sentinel(root, 'linux');
    final commands = FakeCommandExecutor(
      onRun: (invocation) {
        if (invocation.executable == 'dart') {
          final path = invocation
              .arguments[invocation.arguments.indexOf('--output-path') + 1];
          final name = invocation
              .arguments[invocation.arguments.indexOf('--output-name') + 1];
          File(_path(path, '$name.msix')).createSync(recursive: true);
        }
        return const CommandResult(exitCode: 0);
      },
    );
    final context = PackageContext(
      projectRoot: root,
      commands: commands,
      log: logs.add,
    );

    final artifacts = await WindowsPackager().package(
      context,
      const AppVersion(artifact: '1.0.0+1', msix: '1.0.0.1'),
    );

    final output = _path(root.path, 'dist', 'windows');
    final msix = _path(output, 'LottieProbe-1.0.0+1-windows.msix');
    expect(commands.invocations.map(_signature), [
      'flutter|build|windows|--release',
      'dart|run|msix:create|--build-windows|false|--install-certificate|false|--version|1.0.0.1|--output-path|$output|--output-name|LottieProbe-1.0.0+1-windows',
    ]);
    expect(artifacts, [msix]);
    expect(File(msix).existsSync(), isTrue);
    expect(macosSentinel.readAsStringSync(), 'keep');
    expect(linuxSentinel.readAsStringSync(), 'keep');
    final arguments = commands.invocations.last.arguments;
    expect(arguments, isNot(contains('--certificate-password')));
    expect(arguments, containsAllInOrder(['--install-certificate', 'false']));
  });

  test('requires the expected MSIX artifact', () async {
    final context = PackageContext(
      projectRoot: root,
      commands: FakeCommandExecutor(),
      log: logs.add,
    );

    await expectLater(
      WindowsPackager().package(
        context,
        const AppVersion(artifact: '1.0.0+1', msix: '1.0.0.1'),
      ),
      throwsA(
        isA<PackageFailure>().having(
          (error) => error.message,
          'message',
          contains('LottieProbe-1.0.0+1-windows.msix'),
        ),
      ),
    );
  });

  test('stops when MSIX creation fails', () async {
    final commands = FakeCommandExecutor(
      onRun: (invocation) => CommandResult(
        exitCode: invocation.executable == 'dart' ? 5 : 0,
        stderr: invocation.executable == 'dart' ? 'msix failed' : '',
      ),
    );
    final context = PackageContext(
      projectRoot: root,
      commands: commands,
      log: logs.add,
    );

    await expectLater(
      WindowsPackager().package(
        context,
        const AppVersion(artifact: '1.0.0+1', msix: '1.0.0.1'),
      ),
      throwsA(
        isA<PackageFailure>().having(
          (error) => error.message,
          'message',
          contains('dart failed with exit code 5'),
        ),
      ),
    );
  });
}

File _sentinel(Directory root, String platform) {
  final file = File(_path(root.path, 'dist', platform, 'keep'))
    ..createSync(recursive: true);
  file.writeAsStringSync('keep');
  return file;
}

String _signature(CommandInvocation invocation) =>
    [invocation.executable, ...invocation.arguments].join('|');

String _path(String first, String second, [String? third, String? fourth]) => [
  first,
  second,
  third,
  fourth,
].whereType<String>().join(Platform.pathSeparator);
