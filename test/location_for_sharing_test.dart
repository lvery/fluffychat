// SPDX-FileCopyrightText: 2019-Present Christian Kußowski
// SPDX-FileCopyrightText: 2019-Present Contributors to FluffyChat
//
// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:async';

import 'package:fluffychat/utils/location_for_sharing.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:geolocator/geolocator.dart';

import 'utils/test_geolocator.dart';

void main() {
  late GeolocatorPlatform originalPlatform;
  late TestGeolocator platform;

  setUp(() {
    originalPlatform = GeolocatorPlatform.instance;
    platform = TestGeolocator();
    GeolocatorPlatform.instance = platform;
  });

  tearDown(() {
    GeolocatorPlatform.instance = originalPlatform;
    debugDefaultTargetPlatformOverride = null;
  });

  test('A live fix is preferred over a cached position', () async {
    final position = testPosition();
    platform.positionResults.add(() => position);
    platform.lastKnown = testPosition(age: const Duration(minutes: 1));
    final result = await getLocationForSharing();
    expect(result.position, same(position));
    expect(result.isLastKnown, isFalse);
    expect(platform.lastKnownRequests, 0);
  });

  for (final error in <Object>[
    TimeoutException('Fused provider timed out.'),
    PlatformException(code: 'POSITION_UPDATE_FAILURE'),
    const LocationServiceDisabledException(),
  ]) {
    test('Android switches to the system provider after $error', () async {
      final position = testPosition();
      platform.positionResults.addAll([() => throw error, () => position]);
      expect((await getLocationForSharing()).position, same(position));
      expect(platform.settings, hasLength(2));
      final fallback = platform.settings.last as AndroidSettings;
      expect(fallback.forceLocationManager, isTrue);
      expect(fallback.accuracy, LocationAccuracy.medium);
    });
  }

  test('Non-Android fallback uses portable settings', () async {
    debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
    platform.positionResults.addAll([
      () => throw TimeoutException('No fix.'),
      testPosition,
    ]);
    await getLocationForSharing();
    expect(platform.settings.last, isNot(isA<AndroidSettings>()));
  });

  test(
    'A recent cached fix is clearly marked and uses the system cache',
    () async {
      platform.lastKnown = testPosition(age: const Duration(minutes: 1));
      final result = await getLocationForSharing();
      expect(result.position, same(platform.lastKnown));
      expect(result.isLastKnown, isTrue);
      expect(platform.forceLastKnownLocationManager, isTrue);
    },
  );

  for (final age in [const Duration(minutes: 6), const Duration(minutes: -1)]) {
    test('A cached fix with age $age is rejected', () async {
      platform.lastKnown = testPosition(age: age);
      await expectLater(
        getLocationForSharing(),
        throwsA(isA<TimeoutException>()),
      );
    });
  }

  for (final position in [
    testPosition(latitude: double.nan),
    testPosition(latitude: 91),
    testPosition(longitude: 181),
    testPosition(accuracy: double.infinity),
    testPosition(accuracy: -1),
  ]) {
    test('An invalid fix is never offered for sharing: $position', () async {
      platform.positionResults.addAll([() => position, testPosition]);
      platform.lastKnown = position;
      expect((await getLocationForSharing()).isLastKnown, isFalse);
      expect(platform.settings, hasLength(2));
    });
  }

  test('Zero latitude and longitude are valid', () async {
    platform.positionResults.add(() => testPosition(latitude: 0, longitude: 0));
    expect((await getLocationForSharing()).position.latitude, 0);
  });

  test(
    'Android confirms a disabled service with the system provider',
    () async {
      platform.serviceEnabled = false;
      platform.positionResults.add(
        () => throw const LocationServiceDisabledException(),
      );
      await expectLater(
        getLocationForSharing(),
        throwsA(isA<LocationServiceDisabledException>()),
      );
      expect(platform.settings, hasLength(1));
      expect(
        (platform.settings.single as AndroidSettings).forceLocationManager,
        isTrue,
      );
      expect(platform.lastKnownRequests, 0);
    },
  );

  test(
    'A disabled non-Android service stops before location or cache access',
    () async {
      debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
      platform.serviceEnabled = false;
      await expectLater(
        getLocationForSharing(),
        throwsA(isA<LocationServiceDisabledException>()),
      );
      expect(platform.settings, isEmpty);
      expect(platform.lastKnownRequests, 0);
    },
  );

  for (final error in <Object?>[
    null,
    const LocationServiceDisabledException(),
    PlatformException(code: 'LOCATION_SERVICES_UNAVAILABLE'),
  ]) {
    test(
      'Android bypasses a false or failed Google service check: $error',
      () async {
        platform.serviceEnabled = false;
        platform.serviceError = error;
        final position = testPosition();
        platform.positionResults.add(() => position);
        expect((await getLocationForSharing()).position, same(position));
        expect(platform.settings, hasLength(1));
        expect(
          (platform.settings.single as AndroidSettings).forceLocationManager,
          isTrue,
        );
      },
    );
  }

  test('Permission can be requested and then a position obtained', () async {
    platform.permission = LocationPermission.denied;
    platform.positionResults.add(testPosition);
    await getLocationForSharing();
    expect(platform.permissionRequests, 1);
  });

  for (final permission in [
    LocationPermission.denied,
    LocationPermission.deniedForever,
    LocationPermission.unableToDetermine,
  ]) {
    test('Denied permission $permission never reads a fix or cache', () async {
      platform.permission = permission;
      platform.requestedPermission = permission;
      await expectLater(
        getLocationForSharing(),
        throwsA(isA<PermissionDeniedException>()),
      );
      expect(platform.settings, isEmpty);
      expect(platform.lastKnownRequests, 0);
      expect(
        platform.permissionRequests,
        permission == LocationPermission.denied ? 1 : 0,
      );
    });
  }

  test(
    'Revoking permission during acquisition stops fallback and cache access',
    () async {
      platform.positionResults.add(
        () => throw PermissionDeniedException('Revoked'),
      );
      await expectLater(
        getLocationForSharing(),
        throwsA(isA<PermissionDeniedException>()),
      );
      expect(platform.settings, hasLength(1));
      expect(platform.lastKnownRequests, 0);
    },
  );

  test('An unsupported cache preserves the final provider error', () async {
    final error = PlatformException(code: 'POSITION_UPDATE_FAILURE');
    platform.positionResults.addAll([() => throw error, () => throw error]);
    platform.lastKnownError = UnsupportedError('No cache.');
    await expectLater(getLocationForSharing(), throwsA(same(error)));
  });

  testWidgets('Never completing providers and cache have hard timeouts', (
    tester,
  ) async {
    platform.positionResults.addAll([
      () => Completer<Position>().future,
      () => Completer<Position>().future,
    ]);
    platform.lastKnownFuture = Completer<Position?>().future;
    final expectation = expectLater(
      getLocationForSharing(),
      throwsA(isA<TimeoutException>()),
    );
    await tester.pump();
    await tester.pump(const Duration(seconds: 10));
    expect(platform.settings, hasLength(2));
    await tester.pump(const Duration(seconds: 20));
    expect(platform.lastKnownRequests, 1);
    await tester.pump(const Duration(seconds: 3));
    await expectation;
  });

  testWidgets('Android recovers from a hanging Google service check', (
    tester,
  ) async {
    platform.serviceFuture = Completer<bool>().future;
    final position = testPosition();
    platform.positionResults.add(() => position);
    final result = getLocationForSharing();
    await tester.pump(const Duration(seconds: 5));
    expect((await result).position, same(position));
    expect(platform.settings, hasLength(1));
    expect(
      (platform.settings.single as AndroidSettings).forceLocationManager,
      isTrue,
    );
  });

  testWidgets('A never completing permission check times out', (tester) async {
    platform.permissionFuture = Completer<LocationPermission>().future;
    final expectation = expectLater(
      getLocationForSharing(),
      throwsA(isA<TimeoutException>()),
    );
    await tester.pump();
    await tester.pump(const Duration(seconds: 5));
    await expectation;
    expect(platform.settings, isEmpty);
  });

  testWidgets('A never completing permission request times out', (
    tester,
  ) async {
    platform.permission = LocationPermission.denied;
    platform.requestPermissionFuture = Completer<LocationPermission>().future;
    final expectation = expectLater(
      getLocationForSharing(),
      throwsA(isA<TimeoutException>()),
    );
    await tester.pump();
    await tester.pump(const Duration(seconds: 45));
    await expectation;
    expect(platform.settings, isEmpty);
  });
}
