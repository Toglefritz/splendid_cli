---
name: prepare-release
description: Prepare a new Splendid CLI release. Use when the user says they are preparing or cutting a release, asks to update the CHANGELOG, asks about bumping the version number, or asks to publish the CLI to pub.dev. Runs tool/prepare_release.dart to verify readiness.
---

# Preparing a Splendid CLI Release

`tool/prepare_release.dart` checks release readiness. It reports on three steps:

1. **Version consistency.** The version in `pubspec.yaml`, the `cliVersion` constant in `lib/src/utils/cli_version.dart`, and the newest `## x.y.z` heading in `CHANGELOG.md` must all match. The newest changelog section must also contain entries.
2. **Tests.** Runs `dart test` and reports passed, failed, and skipped counts, with the names of failing tests.
3. **Publish dry run.** Runs `dart pub publish --dry-run`. Exit 0 passes, exit 65 is a warning, and anything else fails.

The script exits with code 1 if any step fails.

## When to run it

- The user says they are preparing, cutting, or shipping a release.
- The user asks to update the CHANGELOG or bump version numbers. Make the edits (see below), then run the script to confirm.
- The user asks to publish to pub.dev. Run the script **first**, before any publish command.

## How to run it

From the project root:

```bash
NO_COLOR=1 dart run tool/prepare_release.dart
```

`NO_COLOR=1` removes the spinner and ANSI codes, which keeps the output readable in tool results. The test step can take several minutes, and the suite has been seen to hang. Run the script in the background with output redirected to a log file, for example `nohup sh -c 'NO_COLOR=1 dart run tool/prepare_release.dart' > /tmp/release.log 2>&1 &`. Then poll the log. Stop the run and report a hang instead of waiting indefinitely.

## Bumping the version

Change all three places to the same value:

- `version:` in `pubspec.yaml`
- `cliVersion` in `lib/src/utils/cli_version.dart`
- A new `## x.y.z` section at the top of `CHANGELOG.md`

Pick the number by semantic versioning: patch for fixes, minor for new backward-compatible features, major for breaking changes. If the user has not said which, propose one and ask.

## Writing the CHANGELOG entry

- Match the existing style: a `## x.y.z` heading, `###` topic headings, and `- **Title**: description` bullets.
- Keep it short and about what affects people who use the CLI or the projects it generates.
- Leave out internal tooling (including `tool/prepare_release.dart`), test-only changes, and refactors users cannot see.
- Find what changed with `git log` and `git diff` since the previous release's version commit.

## Reporting results

Summarize each step as passed, warned, or failed. For failures, name the cause (for example, which version file is out of sync, or which tests failed). Fix version and changelog problems directly. Do not change or skip failing tests just to make the script pass. Report them to the user.

## Publishing

Never run `dart pub publish` (without `--dry-run`) unless the user explicitly asks for it. Publishing is permanent on pub.dev and cannot be undone. Even then, run the script first, and if any step failed, stop and ask before continuing. Warnings from the dry run, such as uncommitted changes, should be shown to the user before publishing.
