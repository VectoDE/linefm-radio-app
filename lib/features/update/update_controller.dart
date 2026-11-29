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

  /// Found by the background check, not by "Check now".
  final bool automatic;
}

/// Checks at start and every 12 hours. Nothing is downloaded or installed
/// on its own: the user agrees to the download, then confirms the install.
class UpdateController extends Notifier<UpdateState> {
  static const Duration firstCheckDelay = Duration(seconds: 20);
  static const Duration interval = Duration(hours: 12);

  Timer? _timer;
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
    ref.onDispose(() => _timer?.cancel());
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
  }

  /// Downloads and verifies the offered release. Call only after the user
  /// agreed; the installer is not started here.
  Future<void> download() async {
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
      );
    } on Object catch (e) {
      _fail(e);
    } finally {
      _busy = false;
    }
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

  /// Starts the verified installer. Call only after the user confirmed.
  Future<void> install() async {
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
