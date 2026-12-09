import 'dart:ui' show Size;

import 'package:flutter/foundation.dart' show TargetPlatform;
import 'package:flutter/services.dart' show DeviceOrientation;

/// Orientation of client F with a controller (specs/gamepad.md "Orientace (F)", plan 08 5.1).

/// Shorter side (logical px) below which a device counts as a phone: the Material compact /
/// medium breakpoint. Every iPhone is ≤ 440 px on its shorter side, every iPad ≥ 744 px.
const double phoneShortestSidePx = 600;

/// A phone: iOS or Android with a shorter screen side under [phoneShortestSidePx]. Tablets and
/// desktops keep today's orientation (K9).
bool isPhone(TargetPlatform platform, Size logical) =>
    (platform == TargetPlatform.iOS || platform == TargetPlatform.android) &&
    logical.shortestSide > 0 &&
    logical.shortestSide < phoneShortestSidePx;

/// Phone with a connected controller and the rotate setting on → both landscape orientations;
/// otherwise portrait as before (tablets and desktops too: their portrait lock stays as today).
List<DeviceOrientation> orientations({required bool phone, required bool connected, required bool rotate}) =>
    phone && connected && rotate
    ? const [DeviceOrientation.landscapeLeft, DeviceOrientation.landscapeRight]
    : const [DeviceOrientation.portraitUp];

/// True when [orientations] asks for landscape.
bool wantsLandscape(List<DeviceOrientation> o) => o.contains(DeviceOrientation.landscapeLeft);
