// Computes the next release version. Called from release.yml:
//
//   cd tool/release && dart pub get && dart run next_version.dart \
//     --tags tags.txt --items items.json --subjects subjects.txt //     --milestones milestones.json
//
// --tags      previous release tags, one per line (empty: no release yet);
//             the highest by SemVer counts as the last release
// --items     output of `gh issue list --state open --json labels`
// --subjects  commit subject lines since the last release, one per line
// --pin       optional: release exactly this version (backfill); stage and channel
//             are derived from it, the other inputs only select the last release
// --milestones output of `gh api repos/{owner}/{repo}/milestones?state=closed`
//             (closed milestones titled 0.N / v0.N raise 0.x to 0.N.0)
//
// Output (for $GITHUB_OUTPUT): version=…, tag=…, stage=…, prerelease=…, and
// note=… (only when milestones must reach 0.9 before the release candidate)
import 'dart:convert';
import 'dart:io';

// Relative import on purpose: no package dependency on the Flutter app.
// ignore: avoid_relative_lib_imports
import '../../lib/core/update/app_version.dart';

void main(List<String> args) => exitCode = run(args);

/// Prints the outputs and returns the exit code (2: --items is missing).
int run(List<String> args) {
  final opts = <String, String>{};
  for (var i = 0; i + 1 < args.length; i += 2) {
    opts[args[i].replaceFirst('--', '')] = args[i + 1];
  }
  final tagsPath = opts['tags'];
  final tags = tagsPath == null
      ? const <String>[]
      : File(tagsPath).readAsLinesSync();
  final last = latestRelease(tags);

  final itemsPath = opts['items'];
  if (itemsPath == null) {
    stderr.writeln('--items is missing.');
    return 2;
  }
  final raw = jsonDecode(File(itemsPath).readAsStringSync()) as List<dynamic>;
  final open = raw.map((e) {
    final labels = ((e as Map<String, dynamic>)['labels'] as List<dynamic>)
        .map((l) => (l as Map<String, dynamic>)['name'] as String)
        .toSet();
    return OpenItem(labels);
  });

  final subjectsPath = opts['subjects'];
  final subjects = subjectsPath == null
      ? const <String>[]
      : File(subjectsPath).readAsLinesSync();

  final milestonesPath = opts['milestones'];
  final milestones = milestonesPath == null
      ? const <int>{}
      : milestoneMinors(
          (jsonDecode(File(milestonesPath).readAsStringSync()) as List<dynamic>)
              .map((m) => (m as Map<String, dynamic>)['title'] as String),
        );

  final pin = opts['pin'];
  if (pin != null && pin.isNotEmpty) {
    // Backfill release: the version is given, only stage and channel are derived.
    final pinned = SemVer.tryParse(pin);
    if (pinned == null || pinned.stage == null) {
      stderr.writeln('--pin is not a release version: $pin');
      return 2;
    }
    stdout
      ..writeln('last=${last == null ? '' : 'v$last'}')
      ..writeln('version=$pinned')
      ..writeln('tag=v$pinned')
      ..writeln('stage=${pinned.stage!.name}')
      ..writeln('prerelease=${pinned.isPublishedAsPreRelease}');
    return 0;
  }

  final allowed = stageFromItems(open);
  final next = nextVersion(
    last: last,
    allowed: allowed,
    change: changeKindOf(subjects),
    milestones: milestones,
  );
  final note = zeroNineNote(last: last, allowed: allowed, next: next);
  stdout
    ..writeln('last=${last == null ? '' : 'v$last'}')
    ..writeln('version=$next')
    ..writeln('tag=v$next')
    ..writeln('stage=${next.stage!.name}')
    ..writeln('prerelease=${next.isPublishedAsPreRelease}');
  if (note != null) stdout.writeln('note=$note');
  return 0;
}
