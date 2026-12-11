import 'dart:io';
import 'package:splendid_cli/splendid_cli.dart';

/// CLI entrypoint for the Splendid CLI.
///
/// Delegates argument parsing and execution to [SplendidCommandRunner].
Future<void> main(List<String> arguments) async {
  // Start the once-per-day update check in the background so it overlaps with
  // the command instead of delaying it. Skipped for non-interactive use so
  // piped output and CI logs stay clean.
  final bool interactive =
      stdout.hasTerminal && !Platform.environment.containsKey('CI');
  final UpdateCheckService updateCheck = UpdateCheckService();
  final Future<String?> updateFuture = interactive
      ? updateCheck.checkForUpdate()
      : Future<String?>.value();

  final SplendidCommandRunner runner = SplendidCommandRunner();
  final int code = await runner.run(arguments);

  final String? latestVersion = await updateFuture;
  if (latestVersion != null) {
    stderr.writeln('\n${updateCheck.buildBanner(latestVersion)}\n');
  }
  exit(code);
}
