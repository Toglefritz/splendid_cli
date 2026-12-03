import 'dart:io';

import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:splendid_cli/src/services/update_check_service.dart';
import 'package:splendid_cli/src/utils/cli_version.dart';
import 'package:test/test.dart';

/// Tests for [UpdateCheckService]: once-per-day gating, version comparison,
/// failure tolerance, and banner rendering. No real network is used.
void main() {
  late Directory tempDir;
  late File stateFile;
  int requests = 0;

  UpdateCheckService build({
    required String latest,
    int status = 200,
    DateTime? now,
    String current = '1.0.0',
  }) {
    return UpdateCheckService(
      client: MockClient((http.Request _) async {
        requests++;
        return http.Response('{"latest":{"version":"$latest"}}', status);
      }),
      stateFile: stateFile,
      now: () => now ?? DateTime(2030, 1, 5),
      currentVersion: current,
    );
  }

  setUp(() {
    requests = 0;
    tempDir = Directory.systemTemp.createTempSync('update_check_test');
    stateFile = File('${tempDir.path}/nested/last_update_check');
  });

  tearDown(() => tempDir.deleteSync(recursive: true));

  test('cliVersion matches pubspec.yaml', () {
    final RegExpMatch? match = RegExp(
      r'^version:\s*(\S+)',
      multiLine: true,
    ).firstMatch(File('pubspec.yaml').readAsStringSync());
    expect(cliVersion, match!.group(1));
  });

  test('reports a newer version', () async {
    expect(await build(latest: '1.1.0').checkForUpdate(), '1.1.0');
  });

  test('returns null when up to date', () async {
    expect(await build(latest: '1.0.0').checkForUpdate(), isNull);
  });

  test('checks only once per day', () async {
    expect(await build(latest: '2.0.0').checkForUpdate(), '2.0.0');
    expect(await build(latest: '2.0.0').checkForUpdate(), isNull);
    expect(requests, 1);
  });

  test('checks again on the next day', () async {
    await build(latest: '2.0.0').checkForUpdate();
    final String? next = await build(
      latest: '2.0.0',
      now: DateTime(2030, 1, 6),
    ).checkForUpdate();
    expect(next, '2.0.0');
    expect(requests, 2);
  });

  test('swallows HTTP errors and still records the check', () async {
    expect(await build(latest: '2.0.0', status: 500).checkForUpdate(), isNull);
    expect(stateFile.readAsStringSync(), '2030-01-05');
  });

  test('swallows network exceptions', () async {
    final UpdateCheckService service = UpdateCheckService(
      client: MockClient((http.Request _) async => throw Exception('offline')),
      stateFile: stateFile,
      currentVersion: '1.0.0',
    );
    expect(await service.checkForUpdate(), isNull);
  });

  test('isNewer compares numerically', () {
    expect(UpdateCheckService.isNewer('1.10.0', '1.9.0'), isTrue);
    expect(UpdateCheckService.isNewer('1.0.0', '1.0.0'), isFalse);
    expect(UpdateCheckService.isNewer('0.9.0', '1.0.0'), isFalse);
    expect(UpdateCheckService.isNewer('garbage', '1.0.0'), isFalse);
  });

  test('banner contains versions and upgrade command', () {
    final String banner = build(latest: '1.1.0').buildBanner('1.1.0');
    expect(banner, contains('1.0.0'));
    expect(banner, contains('1.1.0'));
    expect(banner, contains(UpdateCheckService.updateCommand));
  });
}
