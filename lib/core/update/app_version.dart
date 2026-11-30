/// Version arithmetic for releases and the updater.
///
/// Pure Dart without Flutter, so `tool/release/next_version.dart` can use it
/// in CI without a Flutter engine. The version is not hard-coded anywhere in
/// the repository; the release workflow computes it on every merge to main
/// from the last release, closed milestones and the open tickets.
library;

/// Release stages in ascending maturity. alpha and beta only occur in old
/// tags (up to 0.1.0-alpha.45); new releases are 0.x, 1.0.0-rc.N or stable.
enum ReleaseStage {
  alpha,
  beta,
  rc,
  stable;

  /// Stage from the pre-release identifier (`alpha`, `beta`, `rc`); none
  /// means stable.
  static ReleaseStage? fromPreRelease(String? pre) {
    if (pre == null || pre.isEmpty) return stable;
    final head = pre.split('.').first;
    for (final s in values) {
      if (s != stable && s.name == head) return s;
    }
    return null;
  }
}

/// SemVer 2.0.0 (build metadata is ignored when comparing).
class SemVer implements Comparable<SemVer> {
  const SemVer(this.major, this.minor, this.patch, [this.preRelease = '']);

  static final RegExp _re = RegExp(
    r'^v?(0|[1-9]\d*)\.(0|[1-9]\d*)\.(0|[1-9]\d*)'
    r'(?:-([0-9A-Za-z-]+(?:\.[0-9A-Za-z-]+)*))?'
    r'(?:\+[0-9A-Za-z-]+(?:\.[0-9A-Za-z-]+)*)?$',
  );

  /// Reads `1.2.3`, `v1.2.3-rc.4` or `1.2.3+5`; otherwise null.
  static SemVer? tryParse(String input) {
    final m = _re.firstMatch(input.trim());
    if (m == null) return null;
    return SemVer(
      int.parse(m.group(1)!),
      int.parse(m.group(2)!),
      int.parse(m.group(3)!),
      m.group(4) ?? '',
    );
  }

  final int major;
  final int minor;
  final int patch;
  final String preRelease;

  bool get isPreRelease => preRelease.isNotEmpty;

  /// Published as a GitHub pre-release: every 0.x version and every version
  /// with a pre-release identifier. Only 1.0.0 and later stable versions
  /// become "latest" and reach the stores.
  bool get isPublishedAsPreRelease => isPreRelease || major == 0;

  /// Stage of the version; null for an unknown identifier (e.g. `dev`).
  ReleaseStage? get stage => ReleaseStage.fromPreRelease(preRelease);

  /// Running number of the pre-release (`rc.7` -> 7), otherwise 0.
  int get preNumber {
    final parts = preRelease.split('.');
    return parts.length == 2 ? int.tryParse(parts[1]) ?? 0 : 0;
  }

  String get core => '$major.$minor.$patch';

  @override
  String toString() => isPreRelease ? '$core-$preRelease' : core;

  @override
  int compareTo(SemVer other) {
    for (final d in <int>[
      major - other.major,
      minor - other.minor,
      patch - other.patch,
    ]) {
      if (d != 0) return d.sign;
    }
    if (preRelease == other.preRelease) return 0;
    if (preRelease.isEmpty) return 1;
    if (other.preRelease.isEmpty) return -1;
    final a = preRelease.split('.');
    final b = other.preRelease.split('.');
    for (var i = 0; i < a.length && i < b.length; i++) {
      final na = int.tryParse(a[i]);
      final nb = int.tryParse(b[i]);
      int c;
      if (na != null && nb != null) {
        c = na.compareTo(nb);
      } else if (na != null) {
        c = -1;
      } else if (nb != null) {
        c = 1;
      } else {
        c = a[i].compareTo(b[i]);
      }
      if (c != 0) return c.sign;
    }
    return a.length.compareTo(b.length).sign;
  }

  bool operator >(SemVer o) => compareTo(o) > 0;
  bool operator <(SemVer o) => compareTo(o) < 0;

  @override
  bool operator ==(Object other) => other is SemVer && compareTo(other) == 0;

  @override
  int get hashCode => Object.hash(major, minor, patch, preRelease);
}

/// An open ticket, reduced to its labels.
class OpenItem {
  const OpenItem(this.labels);
  final Set<String> labels;
}

const String featureLabel = 'typ:feature';
const String ownerOnlyLabel = 'nur-noch:linefm-studios';

/// Stage the open tickets allow. Only rc and stable change the version
/// (1.0.0-rc.N, then 1.0.0); alpha and beta both mean "still 0.x":
/// - open feature tickets -> alpha,
/// - no feature tickets, others open -> beta,
/// - only tickets labelled `nur-noch:linefm-studios` open -> rc,
/// - nothing open -> stable.
ReleaseStage stageFromItems(Iterable<OpenItem> open) {
  final list = open.toList();
  if (list.isEmpty) return ReleaseStage.stable;
  if (list.every((i) => i.labels.contains(ownerOnlyLabel))) {
    return ReleaseStage.rc;
  }
  if (list.any((i) => i.labels.contains(featureLabel))) {
    return ReleaseStage.alpha;
  }
  return ReleaseStage.beta;
}

/// Kind of change after Conventional Commits, used only from 1.0.0 on.
enum ChangeKind { patch, minor, major }

/// Reads the kind of change from commit subjects.
ChangeKind changeKindOf(Iterable<String> subjects) {
  var kind = ChangeKind.patch;
  final breaking = RegExp(r'^[a-z]+(\([^)]*\))?!:');
  final feat = RegExp(r'^feat(\([^)]*\))?:');
  for (final s in subjects) {
    if (breaking.hasMatch(s) || s.contains('BREAKING CHANGE')) {
      return ChangeKind.major;
    }
    if (feat.hasMatch(s)) kind = ChangeKind.minor;
  }
  return kind;
}

/// Highest minor version 0.x reaches through milestones.
const int maxZeroMinor = 9;

/// Minor numbers of closed milestones titled `0.N`, `v0.N` or `0.N.0`, with
/// N from 1 to [maxZeroMinor]. Other titles are ignored.
Set<int> milestoneMinors(Iterable<String> closedTitles) {
  final re = RegExp(r'^v?0\.([1-9]\d*)(?:\.0)?$');
  final out = <int>{};
  for (final t in closedTitles) {
    final m = re.firstMatch(t.trim());
    if (m == null) continue;
    final minor = int.parse(m.group(1)!);
    if (minor <= maxZeroMinor) out.add(minor);
  }
  return out;
}

/// Highest release version among [tags] (pre-releases alpha/beta/rc or
/// stable); other tags are ignored. Null if there is none.
SemVer? latestRelease(Iterable<String> tags) {
  SemVer? best;
  for (final t in tags) {
    final v = SemVer.tryParse(t);
    if (v == null || v.stage == null) continue;
    if (best == null || v > best) best = v;
  }
  return best;
}

/// First version when there is no release yet.
const SemVer firstVersion = SemVer(0, 1, 0);

/// Next release version.
///
/// - No release yet, or the last one is an old alpha/beta tag of 0.x: its
///   stable core (0.1.0-alpha.45 -> 0.1.0).
/// - Stable 0.x:
///   - only owner-only tickets open ([allowed] rc) or nothing open
///     ([allowed] stable), and the current minor is already
///     [maxZeroMinor] (0.9.x) -> 1.0.0-rc.1; 1.0.0 is only ever reached from
///     an rc, never directly from 0.x;
///   - below 0.[maxZeroMinor] those stages do not move the version, the
///     rules below apply instead and [zeroNineNote] explains why;
///   - a closed milestone `0.N` above the current minor -> 0.N.0 (the
///     highest such N, capped at 0.[maxZeroMinor]);
///   - otherwise a patch bump (0.1.0 -> 0.1.1).
/// - 1.0.0-rc.N: rc.N+1 until nothing is open, then 1.0.0. A ticket that
///   opens again never moves the version back.
/// - From 1.0.0: SemVer bump after [change]; a breaking change starts the
///   next major as X.0.0-beta.1, which then counts up like an rc.
SemVer nextVersion({
  required SemVer? last,
  required ReleaseStage allowed,
  ChangeKind change = ChangeKind.patch,
  Set<int> milestones = const <int>{},
}) {
  if (last == null) return firstVersion;
  final current = last.stage ?? ReleaseStage.alpha;
  if (last.major == 0) {
    if (current != ReleaseStage.stable) {
      return SemVer(0, last.minor, last.patch);
    }
    // The release candidate needs 0.9.x first; 1.0.0 only follows an rc.
    if (last.minor >= maxZeroMinor &&
        (allowed == ReleaseStage.rc || allowed == ReleaseStage.stable)) {
      return const SemVer(1, 0, 0, 'rc.1');
    }
    var target = last.minor;
    for (final m in milestones) {
      if (m > target && m <= maxZeroMinor) target = m;
    }
    if (target > last.minor) return SemVer(0, target, 0);
    return SemVer(0, last.minor, last.patch + 1);
  }
  if (current == ReleaseStage.stable) {
    return switch (change) {
      ChangeKind.major => SemVer(last.major + 1, 0, 0, 'beta.1'),
      ChangeKind.minor => SemVer(last.major, last.minor + 1, 0),
      ChangeKind.patch => SemVer(last.major, last.minor, last.patch + 1),
    };
  }
  if (allowed == ReleaseStage.stable) {
    return SemVer(last.major, last.minor, last.patch);
  }
  return SemVer(
    last.major,
    last.minor,
    last.patch,
    '${current.name}.${last.preNumber + 1}',
  );
}

/// Hint for the release summary when the open tickets would allow a release
/// candidate (or 1.0.0) but the version is still below 0.[maxZeroMinor], so
/// the milestones have to reach 0.9 first. Null when no hint is needed.
/// [next] is the result of [nextVersion] for the same inputs.
String? zeroNineNote({
  required SemVer? last,
  required ReleaseStage allowed,
  required SemVer next,
}) {
  if (last == null || last.major != 0) return null;
  if (allowed != ReleaseStage.rc && allowed != ReleaseStage.stable) {
    return null;
  }
  if (next.major != 0 || next.minor >= maxZeroMinor) return null;
  return 'only owner tasks are open, but milestones must reach '
      '0.$maxZeroMinor before the release candidate';
}

/// Update channel = lowest stage an installation accepts. By default the
/// stage of the running version; a stable 0.x installation follows rc, so
/// it also receives 1.0.0-rc.N. Old alpha/beta installations accept
/// everything newer, including 0.1.0.
ReleaseStage defaultChannelFor(SemVer running) {
  final stage = running.stage ?? ReleaseStage.alpha;
  if (stage == ReleaseStage.stable && running.major == 0) {
    return ReleaseStage.rc;
  }
  return stage;
}

/// A release from the GitHub Releases API.
class ReleaseInfo {
  const ReleaseInfo({required this.tag, this.draft = false});
  final String tag;
  final bool draft;

  SemVer? get version => SemVer.tryParse(tag);
}

/// Newest release that matches [channel] and is newer than [running].
/// Drafts and unreadable tags are ignored.
ReleaseInfo? pickUpdate(
  Iterable<ReleaseInfo> releases, {
  required ReleaseStage channel,
  required SemVer running,
}) {
  ReleaseInfo? best;
  for (final r in releases) {
    final v = r.version;
    if (r.draft || v == null) continue;
    final s = v.stage;
    if (s == null || s.index < channel.index) continue;
    if (!(v > running)) continue;
    if (best == null || v > best.version!) best = r;
  }
  return best;
}
