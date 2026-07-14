import 'dart:async';

import '../../../tool/src/command_executor.dart';

typedef CommandHandler =
    FutureOr<CommandResult> Function(CommandInvocation invocation);

final class FakeCommandExecutor implements CommandExecutor {
  FakeCommandExecutor({Set<String>? availableTools, this.onRun})
    : availableTools = availableTools ?? <String>{};

  final Set<String> availableTools;
  final CommandHandler? onRun;
  final List<String> availabilityChecks = [];
  final List<CommandInvocation> invocations = [];

  @override
  Future<bool> isAvailable(String executable) async {
    availabilityChecks.add(executable);
    return availableTools.contains(executable);
  }

  @override
  Future<CommandResult> run(
    String executable,
    List<String> arguments, {
    required String workingDirectory,
  }) async {
    final invocation = CommandInvocation(
      executable: executable,
      arguments: List.unmodifiable(arguments),
      workingDirectory: workingDirectory,
    );
    invocations.add(invocation);
    return await onRun?.call(invocation) ?? const CommandResult(exitCode: 0);
  }
}
