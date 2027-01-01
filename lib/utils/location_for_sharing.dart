// SPDX-FileCopyrightText: 2019-Present Christian Kußowski
// SPDX-FileCopyrightText: 2019-Present Contributors to FluffyChat
//
// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:geolocator/geolocator.dart';

class LocationForSharing {
  final Position position;
  final bool isLastKnown;

  const LocationForSharing(this.position, {this.isLastKnown = false});
}

/// Tries a different Android provider if Google location services cannot fix.
Future<LocationForSharing> getLocationForSharing() async {
  final isAndroid = !kIsWeb && defaultTargetPlatform == TargetPlatform.android;
  var useSystemProvider = false;
  try {
    final enabled = await Geolocator.isLocationServiceEnabled().timeout(
      const Duration(seconds: 5),
    );
    if (!enabled) {
      if (!isAndroid) throw const LocationServiceDisabledException();
      useSystemProvider = true;
    }
  } catch (_) {
    if (!isAndroid) rethrow;
    // The Android service check also uses Google Play services. Confirm failures
    // with LocationManager, which checks the actual system service itself.
    useSystemProvider = true;
  }
  var permission = await Geolocator.checkPermission().timeout(
    const Duration(seconds: 5),
  );
  if (permission == LocationPermission.denied) {
    permission = await Geolocator.requestPermission().timeout(
      const Duration(seconds: 45),
    );
  }
  if (permission == LocationPermission.denied ||
      permission == LocationPermission.deniedForever ||
      (!kIsWeb && permission == LocationPermission.unableToDetermine)) {
    throw PermissionDeniedException('Location permission denied.');
  }

  final attempts = <LocationSettings>[
    if (!useSystemProvider)
      const LocationSettings(
        accuracy: LocationAccuracy.high,
        timeLimit: Duration(seconds: 10),
      ),
    if (isAndroid)
      AndroidSettings(
        forceLocationManager: true,
        accuracy: LocationAccuracy.medium,
        timeLimit: const Duration(seconds: 20),
      )
    else
      const LocationSettings(
        accuracy: LocationAccuracy.medium,
        timeLimit: Duration(seconds: 20),
      ),
  ];

  Object? lastError;
  StackTrace? lastStackTrace;
  for (final settings in attempts) {
    try {
      final position = await Geolocator.getCurrentPosition(
        locationSettings: settings,
      ).timeout(settings.timeLimit!);
      if (!_isValidPosition(position)) {
        throw StateError('The location provider returned invalid coordinates.');
      }
      return LocationForSharing(position);
    } on PermissionDeniedException {
      rethrow;
    } catch (error, stackTrace) {
      // Only the system provider can confirm that Android location is disabled.
      if (error is LocationServiceDisabledException &&
          (!isAndroid ||
              (settings is AndroidSettings && settings.forceLocationManager))) {
        rethrow;
      }
      lastError = error;
      lastStackTrace = stackTrace;
    }
  }

  // A cached fix is only useful if it is recent. Never present it as a live fix.
  if (!kIsWeb) {
    try {
      final position = await Geolocator.getLastKnownPosition(
        forceAndroidLocationManager: isAndroid,
      ).timeout(const Duration(seconds: 3));
      if (position != null && _isValidPosition(position)) {
        final age = DateTime.now().difference(position.timestamp);
        if (!age.isNegative && age <= const Duration(minutes: 5)) {
          return LocationForSharing(position, isLastKnown: true);
        }
      }
    } on PermissionDeniedException {
      rethrow;
    } on LocationServiceDisabledException {
      rethrow;
    } catch (_) {
      // Preserve the original location error if a cache is not available.
    }
  }

  Error.throwWithStackTrace(lastError!, lastStackTrace!);
}

bool _isValidPosition(Position position) =>
    position.latitude.isFinite &&
    position.latitude.abs() <= 90 &&
    position.longitude.isFinite &&
    position.longitude.abs() <= 180 &&
    position.accuracy.isFinite &&
    position.accuracy >= 0;
