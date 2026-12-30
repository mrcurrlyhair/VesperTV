// Copyright (C) 2026 VesperTV contributors
// SPDX-License-Identifier: GPL-3.0-only

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nox_iptv/services/iphone_duo.dart';

void main() {
  const inner = Size(951, 669);
  const laptop =
      DuoFold(bounds: Rect.fromLTWH(0, 314.5, 951, 40), halfOpen: true);

  test('parse reads the native message', () {
    expect(
        DuoFold.parse({
          'x': 0,
          'y': 314.5,
          'width': 951,
          'height': 40,
          'halfOpen': true,
        }),
        laptop);
    expect(DuoFold.parse(null), isNull);
    expect(DuoFold.parse({'x': 0}), isNull);
    expect(DuoFold.parse({'x': 0, 'y': 0, 'width': 0, 'height': 0}), isNull);
  });

  test('tabletop: half open, fold left to right, on this screen', () {
    expect(laptop.tabletopIn(inner), laptop.bounds);
    expect(DuoFold(bounds: laptop.bounds, halfOpen: false).tabletopIn(inner),
        isNull);
    // Held like a book.
    expect(
        const DuoFold(bounds: Rect.fromLTWH(455.5, 0, 40, 669), halfOpen: true)
            .tabletopIn(inner),
        isNull);
    // Still measured for the other way up / the outer screen.
    expect(laptop.tabletopIn(const Size(669, 951)), isNull);
    expect(laptop.tabletopIn(const Size(466, 678)), isNull);
  });

  testWidgets('the fold reaches MediaQuery and keeps the app\'s state',
      (tester) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
    late MediaQueryData seen;
    final key = GlobalKey();
    await tester.pumpWidget(IphoneDuoFeatures(
      child: Builder(
          key: key,
          builder: (context) {
            seen = MediaQuery.of(context);
            return const SizedBox();
          }),
    ));
    final element = key.currentContext;
    expect(seen.displayFeatures, isEmpty);
    IphoneDuo.fold.value = laptop;
    await tester.pump();
    expect(seen.displayFeatures.single.bounds, laptop.bounds);
    expect(identical(key.currentContext, element), isTrue);
    IphoneDuo.fold.value = null;
    await tester.pump();
    expect(seen.displayFeatures, isEmpty);
    debugDefaultTargetPlatformOverride = null;
  });
}
