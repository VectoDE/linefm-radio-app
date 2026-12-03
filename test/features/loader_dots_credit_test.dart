import 'dart:async';

import 'package:flutter/gestures.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:linefm_radio/features/loader/app_loader.dart';
import 'package:linefm_radio/features/loader/made_by_credit.dart';
import 'package:linefm_radio/platform/desktop/window_reveal.dart';
import 'package:material_ui/material_ui.dart';

import 'feature_host.dart';
import 'remove_before_first_frame.dart';

void main() {
  tearDown(() => pendingWindowReveal = null);

  testWidgets('the dots stop and resume when motion is toggled', (
    tester,
  ) async {
    final host = FeatureHost();
    var animate = true;
    late StateSetter rebuild;
    await tester.pumpWidget(
      host.app(
        Center(
          child: StatefulBuilder(
            builder: (context, setState) {
              rebuild = setState;
              return LoaderMark(compact: true, animate: animate);
            },
          ),
        ),
        scaffold: false,
      ),
    );
    await tester.pump(const Duration(milliseconds: 300));
    expect(tester.hasRunningAnimations, isTrue);
    // Same state, still animating: nothing restarts.
    rebuild(() {});
    await tester.pump();
    expect(tester.hasRunningAnimations, isTrue);
    rebuild(() => animate = false);
    await tester.pump();
    expect(tester.hasRunningAnimations, isFalse);
    // Still off: stays off.
    rebuild(() {});
    await tester.pump();
    expect(tester.hasRunningAnimations, isFalse);
    rebuild(() => animate = true);
    await tester.pump(const Duration(milliseconds: 300));
    expect(tester.hasRunningAnimations, isTrue);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('a gate removed before its first frame callback does nothing', (
    tester,
  ) async {
    loaderShownThisProcess = false;
    await tester.pumpWidget(
      FeatureHost().app(
        const RemoveBeforeFirstFrameCallback(
          child: LoaderGate(child: Text('content')),
        ),
        scaffold: false,
      ),
    );
    await tester.pump();
    expect(find.text('content'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('a gate removed before the window is revealed stays quiet', (
    tester,
  ) async {
    loaderShownThisProcess = false;
    final revealed = Completer<void>();
    pendingWindowReveal = revealed.future;
    final host = FeatureHost();
    await tester.pumpWidget(
      host.app(const LoaderGate(child: Text('content')), scaffold: false),
    );
    await tester.pump();
    await tester.pumpWidget(host.app(const SizedBox(), scaffold: false));
    revealed.complete();
    await tester.pump();
    expect(tester.takeException(), isNull);
  });

  testWidgets('a gate removed while the fade-out is queued stays quiet', (
    tester,
  ) async {
    loaderShownThisProcess = false;
    final revealed = Completer<void>();
    pendingWindowReveal = revealed.future;
    final host = FeatureHost();
    var show = true;
    await tester.pumpWidget(
      host.app(
        StatefulBuilder(
          key: const Key('gate-host'),
          builder: (context, setState) => show
              ? const LoaderGate(child: Text('content'))
              : const SizedBox(),
        ),
        scaffold: false,
      ),
    );
    await tester.pump();
    final element = tester.element(find.byKey(const Key('gate-host')));
    // This callback is registered first, so it runs before the gate's own
    // fade-out callback in the next frame and unmounts the gate.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      show = false;
      element.markNeedsBuild();
      element.owner!.buildScope(element);
      element.owner!.finalizeTree();
    });
    // The reveal queues the fade-out for after the next frame.
    revealed.complete();
    await tester.idle();
    await tester.pump();
    expect(find.text('content'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  group('MadeByCredit', () {
    testWidgets('the author is a link only with a tap handler', (tester) async {
      final host = FeatureHost();
      var taps = 0;
      Future<void> pump(VoidCallback? onTap) => tester.pumpWidget(
        host.app(
          MadeByCredit(
            style: const TextStyle(fontSize: 12),
            authorColor: const Color(0xFFFFFFFF),
            heartColor: const Color(0xFFFF0084),
            onAuthorTap: onTap,
          ),
        ),
      );

      TextSpan? author() {
        TextSpan? found;
        final text = tester.widget<Text>(
          find
              .descendant(
                of: find.byType(MadeByCredit),
                matching: find.byType(Text),
              )
              .first,
        );
        text.textSpan!.visitChildren((span) {
          if (span is TextSpan && span.recognizer != null) found = span;
          return true;
        });
        return found;
      }

      await pump(null);
      expect(author(), isNull);
      await pump(() => taps++);
      final span = author()!;
      (span.recognizer! as TapGestureRecognizer).onTap!();
      expect(taps, 1);
      expect(span.style!.decoration, TextDecoration.underline);
    });
  });
}
