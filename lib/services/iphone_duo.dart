// Copyright (C) 2026 VesperTV contributors
// SPDX-License-Identifier: GPL-3.0-only

import 'dart:async';
import 'dart:ui' show DisplayFeature, DisplayFeatureState, DisplayFeatureType;

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import '../utils/desktop_platform.dart';

/// Where the iPhone Duo's inner screen folds, in window coordinates.
@immutable
class DuoFold {
  const DuoFold({required this.bounds, required this.halfOpen});

  /// The band to keep buttons and text out of.
  final Rect bounds;

  /// Partly folded. Fully open the screen is flat and one piece.
  final bool halfOpen;

  /// Null for no fold (closed, another iPhone) or a message that makes no
  /// sense.
  static DuoFold? parse(Object? message) {
    if (message is! Map) return null;
    double? n(String key) {
      final v = message[key];
      return v is num && v.isFinite ? v.toDouble() : null;
    }

    final x = n('x'), y = n('y'), w = n('width'), h = n('height');
    if (x == null || y == null || w == null || h == null) return null;
    if (w < 0 || h < 0 || (w == 0 && h == 0)) return null;
    return DuoFold(
        bounds: Rect.fromLTWH(x, y, w, h), halfOpen: message['halfOpen'] == true);
  }

  /// Standing like a laptop: half open with the fold running left to right.
  /// The band the player splits at, else null. [screen] guards against a
  /// fold still measured for the other screen or before a rotation.
  Rect? tabletopIn(Size screen) {
    if (!halfOpen || bounds.width <= bounds.height) return null;
    if (bounds.width < screen.width * 0.9 || bounds.width > screen.width + 1) {
      return null;
    }
    if (bounds.top < screen.height * 0.25 ||
        bounds.bottom > screen.height * 0.75) {
      return null;
    }
    return bounds;
  }

  @override
  bool operator ==(Object other) =>
      other is DuoFold && other.bounds == bounds && other.halfOpen == halfOpen;

  @override
  int get hashCode => Object.hash(bounds, halfOpen);
}

/// iPhone Duo (`vespertv/duo`, `VesperDuo` in `ios/Runner/AppDelegate.swift`).
/// Flutter resizes the app itself when the phone opens or closes, but tells
/// Dart nothing about the fold on iOS. Always null on every other device,
/// before iOS 27.1, and in a build made without the iOS 27.1 SDK.
class IphoneDuo {
  static const _channel = MethodChannel('vespertv/duo');
  static bool _started = false;

  static final ValueNotifier<DuoFold?> fold = ValueNotifier(null);

  /// Called once the first page is up: the native side needs its view.
  static Future<void> start() async {
    if (_started || !isIosTarget) return;
    _started = true;
    _channel.setMethodCallHandler((call) async {
      if (call.method == 'fold') fold.value = DuoFold.parse(call.arguments);
    });
    try {
      fold.value = DuoFold.parse(await _channel.invokeMethod<Object>('start'));
    } on PlatformException {
      // No fold known: the ordinary layout.
    } on MissingPluginException {
      // A build without the native part.
    }
  }
}

/// Puts the half-open fold in `MediaQuery.displayFeatures`, where Android's
/// folding phones have theirs: Flutter then opens dialogs, sheets and menus
/// on one side of it.
class IphoneDuoFeatures extends StatefulWidget {
  const IphoneDuoFeatures({super.key, required this.child});

  final Widget child;

  @override
  State<IphoneDuoFeatures> createState() => _IphoneDuoFeaturesState();
}

class _IphoneDuoFeaturesState extends State<IphoneDuoFeatures> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance
        .addPostFrameCallback((_) => unawaited(IphoneDuo.start()));
  }

  @override
  Widget build(BuildContext context) {
    if (!isIosTarget) return widget.child;
    return ValueListenableBuilder<DuoFold?>(
      valueListenable: IphoneDuo.fold,
      // The same tree with and without a fold: another shape would rebuild
      // the whole app (and stop the video) each time the phone is folded.
      builder: (context, fold, child) {
        final media = MediaQuery.of(context);
        return MediaQuery(
          data: fold == null || !fold.halfOpen || media.displayFeatures.isNotEmpty
              ? media
              : media.copyWith(displayFeatures: [
                  DisplayFeature(
                    bounds: fold.bounds,
                    type: DisplayFeatureType.fold,
                    state: DisplayFeatureState.postureHalfOpened,
                  ),
                ]),
          child: child!,
        );
      },
      child: widget.child,
    );
  }
}
