import 'dart:io';

final class CommandResult {
  const CommandResult({
    required this.exitCode,
    this.stdout = '',
    this.stderr = '',
  });

  final int exitCode;
  final String stdout;
  final String stderr;
}

final class CommandInvocation {
  const CommandInvocation({
    required this.executable,
    required this.arguments,
    required this.workingDirectory,
  });

  final String executable;
  final List<String> arguments;
  final String workingDirectory;
}

abstract interface class CommandExecutor {
  Future<bool> isAvailable(String executable);

  Future<CommandResult> run(
    String executable,
    List<String> arguments, {
    required String workingDirectory,
  });
}

final class IoCommandExecutor implements CommandExecutor {
  const IoCommandExecutor();

  @override
  Future<bool> isAvailable(String executable) async {
    final path = Platform.environment['PATH'];
    if (path == null || path.isEmpty) return false;

    final extensions = Platform.isWindows
        ? (Platform.environment['PATHEXT'] ?? '.EXE;.CMD;.BAT')
              .split(';')
              .map((value) => value.toLowerCase())
        : const <String>[''];
    final separator = Platform.isWindows ? ';' : ':';

    for (final rawDirectory in path.split(separator)) {
      final directory = rawDirectory.replaceAll('"', '').trim();
      if (directory.isEmpty) continue;
      for (final extension in extensions) {
        final suffix = executable.toLowerCase().endsWith(extension)
            ? ''
            : extension;
        final candidate = File(
          '$directory${Platform.pathSeparator}$executable$suffix',
        );
        if (await candidate.exists()) return true;
      }
    }
    return false;
  }

  @override
  Future<CommandResult> run(
    String executable,
    List<String> arguments, {
    required String workingDirectory,
  }) async {
    final result = await Process.run(
      executable,
      arguments,
      workingDirectory: workingDirectory,
    );
    return CommandResult(
      exitCode: result.exitCode,
      stdout: result.stdout.toString(),
      stderr: result.stderr.toString(),
    );
  }
}
