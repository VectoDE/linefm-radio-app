import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';
import 'package:linefm_radio/app/navigation.dart';
import 'package:linefm_radio/app/providers.dart';
import 'package:linefm_radio/domain/favorites/favorites_logic.dart';
import 'package:linefm_radio/domain/local_schedule.dart';
import 'package:linefm_radio/domain/player_ui_state.dart';
import 'package:linefm_radio/domain/track.dart';
import 'package:linefm_radio/features/player/music_links_sheet.dart';
import 'package:linefm_radio/features/player/player_actions.dart';
import 'package:linefm_radio/features/player/player_schedule.dart';
import 'package:linefm_radio/features/player/player_strings.dart';
import 'package:linefm_radio/features/player/player_view.dart';
import 'package:linefm_radio/features/settings/platform_info.dart';
import 'package:linefm_radio/features/settings/sleep_timer_row.dart';
import 'package:linefm_radio/l10n/gen/app_localizations.dart';
import 'package:linefm_radio/platform/airplay_button.dart';
import 'package:linefm_radio/services/cast/cast_button.dart';
import 'package:linefm_radio/services/share/music_links.dart';
import 'package:linefm_radio/ui/theme/breakpoints.dart';
import 'package:linefm_radio/ui/theme/tokens.dart';
import 'package:linefm_radio/ui/widgets/named_dialog.dart';
import 'package:material_ui/material_ui.dart';

/// Player screen of the app. Reads the providers, passes data and texts to
/// [PlayerView] and wires up the actions ([PlayerActions]).
///
/// - Phone/tablet in portrait: own screen under the shell header, [embedded]
///   is `false`, the top inset keeps the header clear.
/// - Wide layouts (from 840 dp): fixed column on the right. There the shell sets
///   [embedded] to `true` (without a value: window class `expanded`).
class PlayerScreen extends ConsumerStatefulWidget {
  const PlayerScreen({
    super.key,
    this.embedded,
    this.topInset,
    this.bottomInset,
  });

  /// `null`: automatic by window class.
  final bool? embedded;

  /// Insets for header and navigation. `null`: default (header height
  /// plus status bar, navigation height plus gesture bar).
  final double? topInset;
  final double? bottomInset;

  @override
  ConsumerState<PlayerScreen> createState() => _PlayerScreenState();
}

class _PlayerScreenState extends ConsumerState<PlayerScreen> {
  bool get _isApple =>
      !kIsWeb &&
      (defaultTargetPlatform == TargetPlatform.iOS ||
          defaultTargetPlatform == TargetPlatform.macOS);

  /// Sleep timer directly from the player: the same selection as in the
  /// settings, as a sheet.
  Future<void> _openSleepTimer(BuildContext context) {
    final c = context.linefm;
    return showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      backgroundColor: c.surface,
      // Reading width like dialogs; the height follows the content.
      constraints: const BoxConstraints(maxWidth: 560),
      builder: (context) => NamedSheet(
        label: AppLocalizations.of(context).sleepTimerTitle,
        child: const SafeArea(
          child: Padding(
            padding: EdgeInsets.fromLTRB(
              LinefmSpace.gutter,
              0,
              LinefmSpace.gutter,
              LinefmSpace.md,
            ),
            child: SleepTimerRow(showDivider: false, pickerBelow: true),
          ),
        ),
      ),
    );
  }

  Future<void> _openMusicLinks(PlayerStrings strings, Track track) {
    final actions = ref.read(playerActionsProvider);
    final messenger = ScaffoldMessenger.maybeOf(context);

    Future<void> open(Future<Uri> Function() resolve) async {
      try {
        await actions.openUrl(await resolve());
      } on Object {
        messenger?.showSnackBar(SnackBar(content: Text(strings.linkOpenError)));
      }
    }

    return showMusicLinksSheet(
      context,
      title: strings.openSongIn,
      items: <MusicLinkItem>[
        MusicLinkItem(
          key: 'apple',
          label: strings.musicAppleMusic,
          icon: FontAwesomeIcons.apple,
          onOpen: () => open(() async {
            return await actions.appleMusicUri(track) ?? _appleSearch(track);
          }),
        ),
        MusicLinkItem(
          key: 'spotify',
          label: strings.musicSpotify,
          icon: FontAwesomeIcons.spotify,
          onOpen: () => open(() async => MusicLinks.spotify(track)),
        ),
        MusicLinkItem(
          key: 'youtube',
          label: strings.musicYouTubeMusic,
          icon: FontAwesomeIcons.youtube,
          onOpen: () => open(() async => MusicLinks.youtubeMusic(track)),
        ),
      ],
    );
  }

  /// Fallback if iTunes returns no hit
  /// (and thus no direct link).
  static Uri _appleSearch(Track track) => Uri.https(
    'music.apple.com',
    '/search',
    <String, String>{'term': '${track.artist} ${track.title}'},
  );

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final strings = PlayerStrings.of(l10n);
    final actions = ref.read(playerActionsProvider);

    final station = ref.watch(activeStationProvider);
    final playerState = ref.watch(playerStateProvider).value;
    final track = ref.watch(currentTrackProvider).value;
    final listeners = ref.watch(listenersProvider).value;
    final favorites = ref.watch(favoritesProvider);
    final marquee = ref.watch(settingsProvider.select((s) => s.marquee));

    final status =
        playerState == null ||
            (playerState.station != null && playerState.station != station)
        ? PlayerStatus.idle
        : playerState.status;
    final isFavorite =
        track != null &&
        FavoritesLogic.contains(
          favorites,
          FavoritesLogic.keyFor(
            stationSlug: station.slug,
            artist: track.artist,
            title: track.title,
          ),
        );

    final scheduleAsync = ref.watch(stationScheduleProvider(station.slug));
    final schedule = scheduleAsync.when(
      data: (slots) => ScheduleViewData(
        status: ScheduleStatus.ready,
        entries: LocalSchedule.week(slots, ref.watch(clockProvider).now()),
      ),
      loading: () => const ScheduleViewData(),
      error: (_, _) => const ScheduleViewData(status: ScheduleStatus.error),
    );

    final embedded =
        widget.embedded ?? WindowClass.of(context) == WindowClass.expanded;
    final padding = MediaQuery.paddingOf(context);
    final topInset =
        widget.topInset ??
        (embedded ? 24.0 : padding.top + LinefmMetrics.headerHeight);
    final bottomInset =
        widget.bottomInset ??
        (embedded ? 24.0 : padding.bottom + LinefmMetrics.navHeight + 24);

    return PlayerView(
      data: PlayerViewData(
        station: station,
        track: track,
        coverUrl: track?.artworkUrl,
        status: status,
        listeners: listeners,
        isFavorite: isFavorite,
        marquee: marquee,
        schedule: schedule,
      ),
      strings: strings,
      embedded: embedded,
      television: ref.watch(platformInfoProvider).isTelevision,
      topInset: topInset,
      bottomInset: bottomInset,
      onTogglePlayback: () => actions.togglePlayback().ignore(),
      onShuffle: () => actions.shuffle().ignore(),
      onRetry: () => actions.retry().ignore(),
      onRetrySchedule: () =>
          ref.invalidate(stationScheduleProvider(station.slug)),
      onToggleFavorite: () {
        if (track != null) actions.toggleFavorite(station, track);
      },
      onShare: () {
        if (track != null) actions.shareSong(station, track).ignore();
      },
      onOpenMusicLinks: () {
        if (track != null) _openMusicLinks(strings, track).ignore();
      },
      onSleepTimer: () => unawaited(_openSleepTimer(context)),
      sleepTimerActive: ref.watch(sleepTimerProvider.select((s) => s.isActive)),
      onNextStation: () => actions.stepStation(1).ignore(),
      onPreviousStation: () => actions.stepStation(-1).ignore(),
      onClose: embedded
          ? null
          : () => ref.read(navigationProvider.notifier).go(AppScreen.stations),
      castSlot: const CastButton(),
      airPlaySlot: _isApple ? const AirPlayButton() : null,
    );
  }
}
