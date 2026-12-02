import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:linefm_radio/features/update/update_notices.dart';
import 'package:linefm_radio/l10n/gen/app_localizations.dart';

import '../feature_host.dart';

/// Outside of a Scaffold messenger a notice has nowhere to appear: it is
/// dropped without an error.
void main() {
  testWidgets('a web update without a messenger is ignored', (tester) async {
    final updates = StreamController<void>();
    addTearDown(updates.close);
    final host = FeatureHost();
    await tester.pumpWidget(
      ProviderScope(
        overrides: host.overrides,
        child: Directionality(
          textDirection: TextDirection.ltr,
          child: Localizations(
            locale: const Locale('en'),
            delegates: const <LocalizationsDelegate<dynamic>>[
              AppLocalizations.delegate,
              DefaultWidgetsLocalizations.delegate,
            ],
            child: UpdateNotices(
              webUpdates: () => updates.stream,
              reload: () {},
              child: const Text('body'),
            ),
          ),
        ),
      ),
    );
    updates.add(null);
    await tester.pump();
    expect(tester.takeException(), isNull);
    expect(find.text('body'), findsOneWidget);
  });
}
