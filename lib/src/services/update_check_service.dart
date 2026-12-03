import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;

import 'package:http/http.dart' as http;
import 'package:mason_logger/mason_logger.dart';
import 'package:path/path.dart' as path;

import '../utils/cli_version.dart';

/// Checks pub.dev for a newer version of Splendid CLI at most once per day.
///
/// The date of the last check is stored in `~/.splendid_cli/last_update_check`
/// so that most invocations perform no network request. The check is
/// best-effort: any failure (offline, timeout, malformed response, unwritable
/// cache) is swallowed and results in no banner.
class UpdateCheckService {
  /// Creates an update check service.
  ///
  /// All parameters exist so tests can avoid the network and the real home
  /// directory.
  ///
  /// * [client] - HTTP client used to query pub.dev.
  /// * [stateFile] - File holding the date of the last check.
  /// * [now] - Clock used to determine the current date.
  /// * [currentVersion] - Version of the running CLI.
  UpdateCheckService({
    http.Client? client,
    File? stateFile,
    DateTime Function()? now,
    this.currentVersion = cliVersion,
  }) : _client = client ?? http.Client(),
       _stateFile = stateFile ?? _defaultStateFile(),
       _now = now ?? DateTime.now;

  /// Version of the running CLI.
  final String currentVersion;

  /// HTTP client used to query pub.dev.
  final http.Client _client;

  /// File holding the date (`yyyy-mm-dd`) of the last check.
  final File _stateFile;

  /// Clock used to determine the current date.
  final DateTime Function() _now;

  /// pub.dev API endpoint describing the published package.
  static final Uri _packageUri = Uri.parse(
    'https://pub.dev/api/packages/splendid_cli',
  );

  /// Maximum time to wait for pub.dev before giving up.
  static const Duration _timeout = Duration(seconds: 3);

  /// Command a user runs to upgrade the CLI.
  static const String updateCommand = 'dart pub global activate splendid_cli';

  /// Location of the default state file in the user's home directory.
  static File _defaultStateFile() {
    final String home =
        Platform.environment['HOME'] ??
        Platform.environment['USERPROFILE'] ??
        '.';
    return File(path.join(home, '.splendid_cli', 'last_update_check'));
  }

  /// Returns the latest published version if it is newer than
  /// [currentVersion] and no check has happened yet today.
  ///
  /// Returns `null` when a check already ran today, when the CLI is up to
  /// date, or when anything goes wrong. The date is recorded before the network
  /// request so a failing connection is not retried on every run.
  Future<String?> checkForUpdate() async {
    try {
      final String today = _formatDate(_now());
      if (_stateFile.existsSync() &&
          _stateFile.readAsStringSync().trim() == today) {
        return null;
      }

      _stateFile.parent.createSync(recursive: true);
      _stateFile.writeAsStringSync(today);

      final http.Response response = await _client
          .get(_packageUri)
          .timeout(_timeout);
      if (response.statusCode != 200) {
        return null;
      }

      final Map<String, dynamic> body =
          jsonDecode(response.body) as Map<String, dynamic>;
      final Map<String, dynamic> latest =
          body['latest'] as Map<String, dynamic>;
      final String latestVersion = latest['version'] as String;

      return isNewer(latestVersion, currentVersion) ? latestVersion : null;
    } on Object {
      return null;
    }
  }

  /// Whether [candidate] is a higher `major.minor.patch` than [current].
  ///
  /// Pre-release and build suffixes are ignored. Unparseable input yields
  /// `false`.
  static bool isNewer(String candidate, String current) {
    final List<int>? a = _parse(candidate);
    final List<int>? b = _parse(current);
    if (a == null || b == null) {
      return false;
    }
    for (int i = 0; i < 3; i++) {
      if (a[i] != b[i]) {
        return a[i] > b[i];
      }
    }
    return false;
  }

  /// Parses `major.minor.patch` into three integers, or `null` if invalid.
  static List<int>? _parse(String version) {
    final List<String> parts = version.split(RegExp('[-+]')).first.split('.');
    if (parts.length != 3) {
      return null;
    }
    final List<int?> numbers = parts.map(int.tryParse).toList();
    if (numbers.contains(null)) {
      return null;
    }
    return numbers.cast<int>();
  }

  /// Formats [date] as `yyyy-mm-dd` in local time.
  static String _formatDate(DateTime date) {
    final String month = date.month.toString().padLeft(2, '0');
    final String day = date.day.toString().padLeft(2, '0');
    return '${date.year}-$month-$day';
  }

  /// Builds a boxed, colored terminal banner announcing [latestVersion].
  ///
  /// Box width is computed from the plain-text content so the right border
  /// lines up; colors are applied afterwards and do not affect alignment.
  String buildBanner(String latestVersion) {
    final String title = 'Update available!  $currentVersion → $latestVersion';
    const String runLine = 'Run: $updateCommand';
    final int inner = math.max(title.length, runLine.length) + 4;

    String row(String plain, String Function(String) style) {
      final String padded = '  $plain'.padRight(inner);
      // Style only the text so the padding stays uncolored.
      return '${lightYellow.wrap('│')}'
          '${padded.replaceFirst(plain, style(plain))}'
          '${lightYellow.wrap('│')}';
    }

    final String bar = '─' * inner;
    return <String>[
      lightYellow.wrap('╭$bar╮')!,
      row(title, (String s) => styleBold.wrap(s)!),
      row(runLine, (String s) => cyan.wrap(s)!),
      lightYellow.wrap('╰$bar╯')!,
    ].join('\n');
  }
}
