import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:linefm_radio/app/providers.dart';
import 'package:linefm_radio/domain/sleep_timer/sleep_timer_logic.dart';
import 'package:linefm_radio/domain/track.dart';
import 'package:linefm_radio/features/mini_player/mini_player.dart';
import 'package:linefm_radio/ui/theme/contrast.dart';
import 'package:material_ui/material_ui.dart';

import '../../support/service_doubles.dart';
import '../../support/test_doubles.dart';
import '../stations/stations_test_host.dart';
import 'mini_player_test.dart' show setSize, slotHost;

class _Timer extends NoopSleepTimerService {
  _Timer(this.endsAt);

  final DateTime endsAt;
  SleepTimerState _state = const SleepTimerState();

  @override
  SleepTimerState get state => _state;

  @override
  Future<void> start(SleepTimerMode mode, {Track? currentTrack}) async {
    _state = SleepTimerState(mode: mode, endsAt: endsAt);
  }
}

void main() {
  final start = DateTime(2026, 11, 18, 22);

  Future<FakeClock> run(
    WidgetTester tester,
    Harness Function(FakeClock clock, _Timer timer) build,
  ) async {
    setSize(tester, 390);
    final clock = FakeClock(start);
    final timer = _Timer(start.add(const Duration(minutes: 5)));
    final h = build(clock, timer);
    addTearDown(h.container.dispose);
    await tester.pumpWidget(slotHost(h, const MiniPlayer()));
    await settle(tester);
    await h.container
        .read(sleepTimerProvider.notifier)
        .start(const SleepTimerMinutes(5));
    await settle(tester);
    expect(find.text('Noch 5 Min.'), findsOneWidget);
    return clock;
  }

  Harness harness(FakeClock clock, _Timer timer) => Harness(
    noopSleepTimer: false,
    extra: <Override>[
      clockProvider.overrideWithValue(clock),
      sleepTimerServiceProvider.overrideWithValue(timer),
    ],
  );

  testWidgets('the remaining time refreshes every 15 seconds', (tester) async {
    final clock = await run(tester, harness);
    clock.advance(const Duration(minutes: 2));
    await tester.pump(const Duration(seconds: 15));
    expect(find.text('Noch 3 Min.'), findsOneWidget);
  });

  testWidgets('the line disappears when the end is reached or passed', (
    tester,
  ) async {
    final clock = await run(tester, harness);
    clock.advance(const Duration(minutes: 5));
    await tester.pump(const Duration(seconds: 15));
    expect(find.textContaining('Noch'), findsNothing);

    clock.advance(const Duration(minutes: 1));
    await tester.pump(const Duration(seconds: 15));
    expect(find.textContaining('Noch'), findsNothing);
  });

  testWidgets('a second tap on the popover barrier does nothing', (
    tester,
  ) async {
    setSize(tester, 390);
    final h = Harness();
    addTearDown(h.container.dispose);
    await tester.pumpWidget(slotHost(h, const MiniPlayer()));
    await settle(tester);
    await tester.tap(find.bySemanticsLabel('Lautstärke öffnen'));
    await settle(tester);
    // Both taps arrive before the popover is rebuilt.
    await tester.tapAt(const Offset(5, 5));
    await tester.tapAt(const Offset(5, 5));
    await settle(tester);
    expect(find.bySemanticsLabel('Lautstärke'), findsNothing);
  });

  group('MiniPlayerContrast.worstTextBackground', () {
    const station = Color(0xFF808080);

    Color worst(Color base, {Color? text}) =>
        MiniPlayerContrast.worstTextBackground(
          station: station,
          base: base,
          background: base,
          hasCover: false,
          text: text,
        );

    Color lowest(Color base, Color fg) {
      final all = MiniPlayerContrast.textBackgrounds(
        station: station,
        base: base,
        background: base,
        hasCover: false,
      );
      all.sort(
        (a, b) => Contrast.ratio(fg, a).compareTo(Contrast.ratio(fg, b)),
      );
      return all.first;
    }

    test('picks dark ink for a light background', () {
      const base = Color(0xFFFFFFFF);
      expect(worst(base), lowest(base, Contrast.ink));
    });

    test('picks light paper for a dark background', () {
      const base = Color(0xFF000000);
      expect(worst(base), lowest(base, Contrast.paper));
    });

    test('an explicit text colour is used as given', () {
      const base = Color(0xFF000000);
      const text = Color(0xFF123456);
      expect(worst(base, text: text), lowest(base, text));
    });
  });
}
