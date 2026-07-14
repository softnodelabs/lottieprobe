import 'dart:io';

import 'src/command_executor.dart';
import 'src/package_cli.dart';

Future<void> main(List<String> arguments) async {
  exitCode = await runPackageCli(
    arguments,
    projectRoot: projectRootFromScript(Platform.script),
    hostPlatform: Platform.operatingSystem,
    commands: const IoCommandExecutor(),
    stdout: stdout.writeln,
    stderr: stderr.writeln,
  );
}
