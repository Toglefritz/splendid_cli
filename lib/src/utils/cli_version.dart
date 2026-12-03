/// The version of Splendid CLI that is currently running.
///
/// This value must match the `version` field in `pubspec.yaml`. A unit test
/// enforces this so the two cannot drift apart. It is a constant because a
/// globally activated CLI cannot reliably locate its own `pubspec.yaml` at
/// runtime.
const String cliVersion = '11.1.0';
