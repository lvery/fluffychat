// SPDX-FileCopyrightText: 2019-Present Christian Kußowski
// SPDX-FileCopyrightText: 2019-Present Contributors to FluffyChat
//
// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:async';

import 'package:geolocator/geolocator.dart';

class TestGeolocator extends GeolocatorPlatform {
  bool serviceEnabled = true;
  Object? serviceError;
  Future<bool>? serviceFuture;
  LocationPermission permission = LocationPermission.whileInUse;
  Future<LocationPermission>? permissionFuture;
  LocationPermission requestedPermission = LocationPermission.whileInUse;
  Future<LocationPermission>? requestPermissionFuture;
  int permissionRequests = 0;
  final positionResults = <FutureOr<Position> Function()>[];
  final settings = <LocationSettings>[];
  Position? lastKnown;
  Object? lastKnownError;
  Future<Position?>? lastKnownFuture;
  int lastKnownRequests = 0;
  bool? forceLastKnownLocationManager;
  int appSettingsRequests = 0;
  int locationSettingsRequests = 0;

  @override
  Future<bool> isLocationServiceEnabled() async {
    if (serviceError != null) throw serviceError!;
    return await (serviceFuture ?? Future.value(serviceEnabled));
  }

  @override
  Future<LocationPermission> checkPermission() async =>
      await (permissionFuture ?? Future.value(permission));

  @override
  Future<LocationPermission> requestPermission() async {
    permissionRequests++;
    return await (requestPermissionFuture ?? Future.value(requestedPermission));
  }

  @override
  Future<Position> getCurrentPosition({
    LocationSettings? locationSettings,
  }) async {
    settings.add(locationSettings!);
    if (positionResults.isEmpty) throw TimeoutException('No location fix.');
    return await positionResults.removeAt(0)();
  }

  @override
  Future<Position?> getLastKnownPosition({
    bool forceLocationManager = false,
  }) async {
    lastKnownRequests++;
    forceLastKnownLocationManager = forceLocationManager;
    if (lastKnownError != null) throw lastKnownError!;
    return await (lastKnownFuture ?? Future.value(lastKnown));
  }

  @override
  Future<bool> openAppSettings() async {
    appSettingsRequests++;
    return true;
  }

  @override
  Future<bool> openLocationSettings() async {
    locationSettingsRequests++;
    return true;
  }
}

Position testPosition({
  Duration age = Duration.zero,
  double latitude = 31.2304,
  double longitude = 121.4737,
  double accuracy = 20,
}) => Position(
  latitude: latitude,
  longitude: longitude,
  timestamp: DateTime.now().subtract(age),
  accuracy: accuracy,
  altitude: 0,
  altitudeAccuracy: 0,
  heading: 0,
  headingAccuracy: 0,
  speed: 0,
  speedAccuracy: 0,
);
