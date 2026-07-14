import 'dart:io';

import 'command_executor.dart';
import 'package_context.dart';
import 'package_models.dart';
import 'package_runner.dart';
import 'packagers/linux_packager.dart';
import 'packagers/macos_packager.dart';
import 'packagers/windows_packager.dart';

Directory projectRootFromScript(Uri script) =>
    File.fromUri(script).parent.parent;

Future<int> runPackageCli(
  List<String> arguments, {
  required Directory projectRoot,
  required String hostPlatform,
  required CommandExecutor commands,
  required void Function(String message) stdout,
  required void Function(String message) stderr,
}) async {
  final context = PackageContext(
    projectRoot: projectRoot,
    commands: commands,
    log: stdout,
  );
  final runner = PackageRunner(
    context: context,
    hostPlatform: hostPlatform,
    packagers: {
      PackageTarget.macos: MacosPackager(),
      PackageTarget.windows: WindowsPackager(),
      PackageTarget.linux: LinuxPackager(),
    },
  );

  try {
    final artifacts = await runner.package(arguments);
    for (final artifact in artifacts) {
      stdout('Created: $artifact');
    }
    return 0;
  } on PackageFailure catch (error) {
    stderr('Packaging failed: ${error.message}');
    return _isUsageFailure(error.message) ? 64 : 1;
  }
}

bool _isUsageFailure(String message) =>
    message.startsWith('Usage:') ||
    message.startsWith('Unsupported platform') ||
    message.startsWith('Unsupported host') ||
    message.startsWith('Cannot package');
