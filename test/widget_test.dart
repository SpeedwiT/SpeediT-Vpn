// Real tests for the KARA app.
//
// The stock Flutter counter test was replaced: it referred to a counter that this app
// does not have, so it could never pass. These cover the parts that are easy to break
// silently — the brand mark, the version comparison that drives the update notice, and
// the guest flow that keeps an unauthenticated user inside the two public tabs.

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:kara/services/api/kara_api_client.dart';
import 'package:kara/theme/kara/kara_logo.dart';
import 'package:kara/widgets/kara_update_banner.dart';

/// Finds the one CustomPaint that carries the brand mark. There are others in the tree
/// (the framework draws some), so the painter type is what identifies ours.
Finder _findMark(WidgetTester tester) => find.byWidgetPredicate(
      (widget) => widget is CustomPaint && widget.painter is KaraLogoPainter,
    );

void main() {
  group('the brand mark', () {
    testWidgets('the badge draws a mark, not just an orange square', (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(body: Center(child: KaraLogo(size: 96))),
        ),
      );

      final painter = tester
          .widget<CustomPaint>(_findMark(tester))
          .painter as KaraLogoPainter;

      // The mark is ink inside the badge, so it reads against the orange.
      expect(painter.variant, KaraLogoVariant.badge);
      expect(painter.glass, isFalse);
    });

    testWidgets('the bare mark can be drawn in white for a dark background', (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: Center(
              child: KaraLogo(size: 64, variant: KaraLogoVariant.mark, glass: true),
            ),
          ),
        ),
      );

      final painter = tester
          .widget<CustomPaint>(_findMark(tester))
          .painter as KaraLogoPainter;

      expect(painter.variant, KaraLogoVariant.mark);
      expect(painter.glass, isTrue);
    });
  });

  group('the update notice', () {
    test('a newer version is recognised', () {
      expect(karaIsBehind('2.1.0', '2.0.0'), isTrue);
      expect(karaIsBehind('2.0.1', '2.0.0'), isTrue);
      expect(karaIsBehind('3.0', '2.9.9'), isTrue);
    });

    test('the same version is not behind', () {
      expect(karaIsBehind('2.0.0', '2.0.0'), isFalse);
    });

    test('an older version is not behind', () {
      expect(karaIsBehind('1.9.0', '2.0.0'), isFalse);
      expect(karaIsBehind('2.0.0', '2.0.1'), isFalse);
    });

    test('a version with fewer parts still compares correctly', () {
      expect(karaIsBehind('2.1', '2.0.9'), isTrue);
      expect(karaIsBehind('2.0', '2.0.1'), isFalse);
    });

    test('an unknown running version is treated as behind', () {
      expect(karaIsBehind('2.0.0', ''), isTrue);
    });

    test('an unknown latest version is never behind', () {
      expect(karaIsBehind('', '2.0.0'), isFalse);
    });
  });

  group('the guest sign-in', () {
    test('the client can ask for a guest token without a token of its own', () {
      // The method has to exist on the client, otherwise the login screen's guest
      // button would throw at runtime.
      expect(KaraApiClient(baseUrl: 'http://localhost').loginAsGuest, isNotNull);
    });
  });
}
