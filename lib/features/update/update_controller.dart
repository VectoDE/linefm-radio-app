import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:http/http.dart' as http;
import 'package:linefm_radio/app/providers.dart';
import 'package:linefm_radio/core/config/app_config.dart';
import 'package:linefm_radio/core/update/app_version.dart';
import 'package:linefm_radio/core/update/update_platform.dart' as platform;
import 'package:linefm_radio/core/update/update_policy.dart';
import 'package:linefm_radio/core/update/update_service.dart';

/// Real updater service. Null (the default) = no network, as in tests and
/// previews; main() sets it only when UPDATER_ENABLED is true.
final updateServiceProvider = Provider<UpdateService?>((ref) => null);

/// Operating system of this installation; null on web and mobile.
final updateTargetProvider = Provider<DesktopTarget?>(
  (ref) => platform.currentDesktopTarget(),
);

/// Creates the file the installer is downloaded into.
final updateSinkFactoryProvider = Provider<DownloadSink Function(String name)>(
  (ref) => platform.createDownloadSink,
);

/// Starts the verified installer.
final updateLauncherProvider =
    Provider<Future<void> Function(String path, DesktopTarget target)>(
      (ref) => platform.launchInstaller,
    );

/// Time between the automatic-install notice and the installer start;
/// shortened in tests.
final updateAutoInstallDelayProvider = Provider<Duration>(
  (ref) => UpdateController.autoInstallNotice,
);

/// Overrides main() adds for the updater (GitHub releases of this
/// repository only). Store builds compile with UPDATER_ENABLED=false and get
/// none: no client, no request. The client is created with the first use and
/// closed with the container.
List<Override> updaterOverrides(
  AppConfig config, {
  http.Client Function() clientFactory = http.Client.new,
}) => <Override>[
  if (config.updaterEnabled)
    updateServiceProvider.overrideWith((ref) {
      final client = clientFactory();
      ref.onDispose(client.close);
      return UpdateService(client);
    }),
];

enum UpdatePhase {
  /// Updater off (compile-time flag, development build, web or mobile).
  inactive,
  idle,
  checking,
  upToDate,

  /// A newer release exists; nothing is downloaded until the user agrees.
  available,
  downloading,

  /// Downloaded and checked; waits for the user to confirm the install.
  ready,
  installing,
  failed,
}

class UpdateState {
  const UpdateState(
    this.phase, {
    this.version,
    this.progress,
    this.failure,
    this.path,
    this.automatic = false,
  });

  final UpdatePhase phase;

  /// Version of the update (available, downloading, ready).
  final SemVer? version;

  /// 0..1 while downloading.
  final double? progress;
  final UpdateFailure? failure;

  /// Path of the verified installer (ready).
  final String? path;

  /// Found by the background check, not by "Check now". In [UpdatePhase.ready]
  /// it means the automatic install is pending: it starts after
  /// [UpdateController.autoInstallNotice] unless the user cancels it.
  final bool automatic;
}

/// Checks at start and every 12 hours.
///
/// With "Install updates automatically" on (the default), a release found by
/// the background check is downloaded and verified on its own; after a
/// notice of [autoInstallNotice] the installer starts unless the user
/// cancels. This only ever runs in direct-download builds: without the
/// compiled-in updater, a desktop target and the service the controller
/// stays [UpdatePhase.inactive]. The install is reachable only through a
/// finished [download], which fails closed when the Ed25519 signature of
/// SHA256SUMS.txt is missing or wrong, or the checksum does not match.
///
/// With the switch off, or after "Check now", the user agrees to the
/// download and confirms the install.
class UpdateController extends Notifier<UpdateState> {
  static const Duration firstCheckDelay = Duration(seconds: 20);
  static const Duration interval = Duration(hours: 12);

  /// Time between the notice and the start of an automatic install.
  static const Duration autoInstallNotice = Duration(seconds: 15);

  Timer? _timer;
  Timer? _installTimer;
  bool _busy = false;
  UpdateCandidate? _candidate;

  SemVer? get _running =>
      SemVer.tryParse(ref.read(appConfigProvider).appVersion);

  /// Channel in effect: the settings choice, else config/updater.yaml.
  UpdateChannel get channel {
    final chosen = ref.read(settingsProvider).updateChannel;
    return UpdateChannel.parse(
      chosen.isNotEmpty ? chosen : ref.read(appConfigProvider).updaterChannel,
    );
  }

  /// Lowest release stage the current channel accepts; null without a
  /// release version (development build).
  ReleaseStage? get stage {
    final running = _running;
    return running == null ? null : channel.resolve(running);
  }

  @override
  UpdateState build() {
    final config = ref.watch(appConfigProvider);
    final active =
        config.updaterEnabled &&
        _running != null &&
        ref.watch(updateTargetProvider) != null &&
        ref.watch(updateServiceProvider) != null;
    ref.onDispose(() {
      _timer?.cancel();
      _installTimer?.cancel();
    });
    if (!active) return const UpdateState(UpdatePhase.inactive);
    _timer = Timer(firstCheckDelay, _scheduled);
    return const UpdateState(UpdatePhase.idle);
  }

  void _scheduled() {
    _timer = Timer(interval, _scheduled);
    unawaited(checkNow(manual: false));
  }

  bool get _locked =>
      _busy ||
      state.phase == UpdatePhase.inactive ||
      state.phase == UpdatePhase.downloading ||
      state.phase == UpdatePhase.ready ||
      state.phase == UpdatePhase.installing;

  /// Looks for a newer release. A background check ([manual] false) stays
  /// quiet about the version the user skipped; "Check now" offers it again.
  Future<void> checkNow({bool manual = true}) async {
    final service = ref.read(updateServiceProvider);
    final target = ref.read(updateTargetProvider);
    final running = _running;
    if (_locked || service == null || target == null || running == null) {
      return;
    }
    _busy = true;
    try {
      state = const UpdateState(UpdatePhase.checking);
      final candidate = await service.check(
        running: running,
        channel: channel,
        target: target,
      );
      final skipped = SemVer.tryParse(
        ref.read(settingsProvider).skippedUpdateVersion,
      );
      if (candidate == null || (!manual && candidate.version == skipped)) {
        _candidate = null;
        state = const UpdateState(UpdatePhase.upToDate);
        return;
      }
      _candidate = candidate;
      state = UpdateState(
        UpdatePhase.available,
        version: candidate.version,
        automatic: !manual,
      );
    } on Object catch (e) {
      _fail(e);
    } finally {
      _busy = false;
    }
    if (!manual &&
        state.phase == UpdatePhase.available &&
        ref.read(settingsProvider).autoInstallUpdates) {
      await download(automatic: true);
    }
  }

  /// Downloads and verifies the offered release. Called after the user
  /// agreed, or by the background check with [automatic] when automatic
  /// installs are on; then the install is scheduled after
  /// [autoInstallNotice]. The installer is not started here.
  Future<void> download({bool automatic = false}) async {
    final service = ref.read(updateServiceProvider);
    final candidate = _candidate;
    if (_busy ||
        state.phase != UpdatePhase.available ||
        service == null ||
        candidate == null) {
      return;
    }
    _busy = true;
    try {
      state = UpdateState(
        UpdatePhase.downloading,
        version: candidate.version,
        progress: 0,
      );
      final sink = ref.read(updateSinkFactoryProvider)(
        candidate.installer.name,
      );
      final path = await service.download(
        candidate,
        sink,
        onProgress: (received, total) {
          state = UpdateState(
            UpdatePhase.downloading,
            version: candidate.version,
            progress: total == 0 ? null : received / total,
          );
        },
      );
      state = UpdateState(
        UpdatePhase.ready,
        version: candidate.version,
        path: path,
        automatic: automatic,
      );
      if (automatic) {
        _installTimer?.cancel();
        _installTimer = Timer(
          ref.read(updateAutoInstallDelayProvider),
          _autoInstall,
        );
      }
    } on Object catch (e) {
      _fail(e);
    } finally {
      _busy = false;
    }
  }

  /// Fires after the notice. Installs only while the verified download is
  /// still pending as automatic and the switch is still on.
  void _autoInstall() {
    _installTimer = null;
    if (state.phase != UpdatePhase.ready ||
        !state.automatic ||
        !ref.read(settingsProvider).autoInstallUpdates) {
      return;
    }
    unawaited(install());
  }

  /// "Not now" on the notice: the verified download stays ready and waits
  /// for the user to tap "Install".
  void cancelAutoInstall() {
    _installTimer?.cancel();
    _installTimer = null;
    if (state.phase != UpdatePhase.ready || !state.automatic) return;
    state = UpdateState(
      UpdatePhase.ready,
      version: state.version,
      path: state.path,
    );
  }

  /// Remembers the offered version as skipped. Background checks stay
  /// quiet until a newer release appears.
  void skip() {
    final version = state.version;
    if (state.phase != UpdatePhase.available || version == null) return;
    ref
        .read(settingsProvider.notifier)
        .update((s) => s.copyWith(skippedUpdateVersion: version.toString()));
    _candidate = null;
    state = const UpdateState(UpdatePhase.upToDate);
  }

  void _fail(Object error) {
    state = UpdateState(
      UpdatePhase.failed,
      failure: error is UpdateException ? error.failure : UpdateFailure.network,
      version: _candidate?.version,
    );
  }

  /// Starts the verified installer: after the user confirmed, or after the
  /// notice of an automatic install.
  Future<void> install() async {
    _installTimer?.cancel();
    _installTimer = null;
    final path = state.path;
    final target = ref.read(updateTargetProvider);
    if (state.phase != UpdatePhase.ready || path == null || target == null) {
      return;
    }
    final version = state.version;
    state = UpdateState(UpdatePhase.installing, version: version, path: path);
    try {
      await ref.read(updateLauncherProvider)(path, target);
    } on Object {
      state = UpdateState(
        UpdatePhase.failed,
        failure: UpdateFailure.launchFailed,
        version: version,
      );
    }
  }
}

final updateControllerProvider =
    NotifierProvider<UpdateController, UpdateState>(UpdateController.new);
