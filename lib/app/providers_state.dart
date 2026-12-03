part of 'providers.dart';

// ----------------------------------------------------------- Persisted

class FavoritesNotifier extends Notifier<List<Favorite>> {
  @override
  List<Favorite> build() {
    final stored = ref.read(prefsProvider).readFavorites();
    if (ref.read(buildFlagsProvider).screenshotMode && stored.isEmpty) {
      return screenshotFavorites(screenshotLanguage(ref));
    }
    return stored;
  }

  void toggle(Favorite favorite) {
    state = FavoritesLogic.toggle(state, favorite);
    unawaited(
      ref.read(prefsProvider).writeFavorites(state).catchError(_logPrefsError),
    );
  }

  void remove(String key) {
    state = FavoritesLogic.remove(state, key);
    unawaited(
      ref.read(prefsProvider).writeFavorites(state).catchError(_logPrefsError),
    );
  }

  /// "Undo" after removal: puts [favorite] back at [index]. If it is back
  /// in the meantime, the list stays unchanged.
  void restore(Favorite favorite, int index) {
    if (FavoritesLogic.contains(state, favorite.key)) return;
    final next = <Favorite>[...state]
      ..insert(index.clamp(0, state.length), favorite);
    state = next;
    unawaited(
      ref.read(prefsProvider).writeFavorites(state).catchError(_logPrefsError),
    );
  }

  /// Merges imported favorites with the existing ones (duplicates count
  /// once) and returns the number of new ones.
  int importFavorites(List<Favorite> imported) {
    final merged = FavoritesImport.merge(state, imported);
    state = merged.favorites;
    unawaited(
      ref.read(prefsProvider).writeFavorites(state).catchError(_logPrefsError),
    );
    return merged.added;
  }
}

final favoritesProvider = NotifierProvider<FavoritesNotifier, List<Favorite>>(
  FavoritesNotifier.new,
);

class SettingsNotifier extends Notifier<AppSettings> {
  @override
  AppSettings build() => ref.read(prefsProvider).readSettings();

  void update(AppSettings Function(AppSettings current) change) {
    state = change(state);
    unawaited(
      ref.read(prefsProvider).writeSettings(state).catchError(_logPrefsError),
    );
  }
}

final settingsProvider = NotifierProvider<SettingsNotifier, AppSettings>(
  SettingsNotifier.new,
);

/// Storage confirmation (storage notice, on all platforms).
class StorageConsentNotifier extends Notifier<bool> {
  @override
  bool build() => ref.read(prefsProvider).storageConsent;

  Future<void> set({required bool value}) async {
    state = value;
    await ref.read(prefsProvider).setStorageConsent(value: value);
  }
}

final storageConsentProvider = NotifierProvider<StorageConsentNotifier, bool>(
  StorageConsentNotifier.new,
);

/// null = not decided yet.
class TelemetryConsentNotifier extends Notifier<bool?> {
  @override
  bool? build() => ref.read(prefsProvider).readTelemetryConsent();

  Future<void> set({required bool? value}) async {
    state = value;
    await ref.read(prefsProvider).writeTelemetryConsent(value: value);
    await ref.read(telemetryProvider).setConsent(value: value ?? false);
  }
}

final telemetryConsentProvider =
    NotifierProvider<TelemetryConsentNotifier, bool?>(
      TelemetryConsentNotifier.new,
    );

// ------------------------------------------------------- Timer, alarm, cast

class SleepTimerNotifier extends Notifier<SleepTimerState> {
  @override
  SleepTimerState build() {
    final service = ref.watch(sleepTimerServiceProvider);
    // The service itself reports expiry, fade-out and remaining time.
    final sub = service.states.listen((s) => state = s);
    ref.onDispose(sub.cancel);
    return service.state;
  }

  Future<void> start(SleepTimerMode mode, {Track? currentTrack}) async {
    final service = ref.read(sleepTimerServiceProvider);
    await service.start(mode, currentTrack: currentTrack);
    state = service.state;
  }

  Future<void> cancel() async {
    final service = ref.read(sleepTimerServiceProvider);
    await service.cancel();
    state = service.state;
  }
}

final sleepTimerProvider =
    NotifierProvider<SleepTimerNotifier, SleepTimerState>(
      SleepTimerNotifier.new,
    );

class AlarmNotifier extends Notifier<List<AlarmRule>> {
  @override
  List<AlarmRule> build() {
    final stored = ref.read(prefsProvider).readAlarms();
    // Older one-off rules without a fixed date get one now.
    return AlarmSchedule.withFiresAt(
      stored,
      stored,
      ref.read(clockProvider).now(),
    );
  }

  Future<void> setRules(List<AlarmRule> rules) async {
    // One-off rules get their fixed date when switched on/changed.
    final next = AlarmSchedule.withFiresAt(
      rules,
      state,
      ref.read(clockProvider).now(),
    );
    state = next;
    await ref.read(prefsProvider).writeAlarms(next);
    await ref.read(alarmCoordinatorProvider).rescheduleAll(next);
  }
}

final alarmProvider = NotifierProvider<AlarmNotifier, List<AlarmRule>>(
  AlarmNotifier.new,
);

final castProvider = StreamProvider<CastState>(
  (ref) => ref.watch(castServiceProvider).states,
);
