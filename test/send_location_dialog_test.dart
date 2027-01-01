// SPDX-FileCopyrightText: 2019-Present Christian Kußowski
// SPDX-FileCopyrightText: 2019-Present Contributors to FluffyChat
//
// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:fluffychat/l10n/l10n.dart';
import 'package:fluffychat/pages/chat/send_location_dialog.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:geolocator/geolocator.dart';
import 'package:material_ui/material_ui.dart';
import 'package:matrix/matrix.dart';

import 'utils/test_geolocator.dart';

class _Room extends Fake implements Room {
  int calls = 0;
  bool fail = false;
  bool returnNull = false;
  String? body;
  String? uri;
  DateTime? timestamp;
  Completer<EventId?>? pendingSend;

  @override
  Future<EventId?> sendLocation(
    String body,
    String geoUri, {
    String? txid,
    DateTime? ts,
    String assetType = 'm.self',
  }) async {
    calls++;
    this.body = body;
    uri = geoUri;
    timestamp = ts;
    if (fail) throw Exception('Test send failure');
    if (returnNull) return null;
    return await (pendingSend?.future ??
        Future.value(EventId('location-event')));
  }
}

// Serve a one-pixel PNG for map tiles so these tests never contact a tile server.
class _TileOverrides extends HttpOverrides {
  @override
  HttpClient createHttpClient(SecurityContext? context) => _TileClient();
}

class _TileClient extends Fake implements HttpClient {
  @override
  Future<HttpClientRequest> openUrl(String method, Uri url) async =>
      _TileRequest();

  @override
  Future<HttpClientRequest> getUrl(Uri url) async => _TileRequest();

  @override
  void close({bool force = false}) {}

  @override
  dynamic noSuchMethod(Invocation invocation) =>
      invocation.isSetter ? null : super.noSuchMethod(invocation);
}

class _TileHeaders extends Fake implements HttpHeaders {
  @override
  void set(String name, Object value, {bool preserveHeaderCase = false}) {}

  @override
  void forEach(void Function(String, List<String>) action) {}
}

class _TileRequest extends Fake implements HttpClientRequest {
  @override
  final HttpHeaders headers = _TileHeaders();

  @override
  Future<void> addStream(Stream<List<int>> stream) => stream.drain<void>();

  @override
  Future<HttpClientResponse> close() async => _TileResponse();

  @override
  void abort([Object? exception, StackTrace? stackTrace]) {}

  @override
  dynamic noSuchMethod(Invocation invocation) =>
      invocation.isSetter ? null : super.noSuchMethod(invocation);
}

class _TileResponse extends Stream<List<int>> implements HttpClientResponse {
  static final bytes = base64Decode(
    'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mP8/x8AAwMCAO+a0e8AAAAASUVORK5CYII=',
  );

  @override
  int get statusCode => HttpStatus.ok;

  @override
  int get contentLength => bytes.length;

  @override
  final HttpHeaders headers = _TileHeaders();

  @override
  bool get isRedirect => false;

  @override
  bool get persistentConnection => false;

  @override
  String get reasonPhrase => 'OK';

  @override
  HttpClientResponseCompressionState get compressionState =>
      HttpClientResponseCompressionState.notCompressed;

  @override
  StreamSubscription<List<int>> listen(
    void Function(List<int>)? onData, {
    Function? onError,
    void Function()? onDone,
    bool? cancelOnError,
  }) => Stream.value(bytes).listen(
    onData,
    onError: onError,
    onDone: onDone,
    cancelOnError: cancelOnError,
  );

  @override
  dynamic noSuchMethod(Invocation invocation) =>
      throw UnimplementedError(invocation.memberName.toString());
}

void main() {
  late GeolocatorPlatform originalPlatform;
  late HttpOverrides? originalHttpOverrides;
  late TestGeolocator platform;
  late _Room room;

  setUp(() {
    originalPlatform = GeolocatorPlatform.instance;
    originalHttpOverrides = HttpOverrides.current;
    HttpOverrides.global = _TileOverrides();
    platform = TestGeolocator();
    GeolocatorPlatform.instance = platform;
    room = _Room();
  });

  tearDown(() {
    GeolocatorPlatform.instance = originalPlatform;
    HttpOverrides.global = originalHttpOverrides;
  });

  Future<void> openDialog(WidgetTester tester) async {
    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('en'),
        localizationsDelegates: L10n.localizationsDelegates,
        supportedLocales: L10n.supportedLocales,
        home: Scaffold(
          body: Builder(
            builder: (context) => TextButton(
              onPressed: () => showDialog<void>(
                context: context,
                builder: (_) => SendLocationDialog(room: room),
              ),
              child: const Text('Open'),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Open'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
  }

  testWidgets('Hanging providers leave loading and allow retry', (
    tester,
  ) async {
    platform.positionResults.addAll([
      () => Completer<Position>().future,
      () => Completer<Position>().future,
    ]);
    platform.lastKnownFuture = Completer<Position?>().future;
    await openDialog(tester);
    final state = tester.state<SendLocationDialogState>(
      find.byType(SendLocationDialog),
    );
    expect(state.isLocating, isTrue);
    await tester.pump(const Duration(seconds: 10));
    await tester.pump(const Duration(seconds: 20));
    await tester.pump(const Duration(seconds: 3));
    await tester.pumpAndSettle();
    expect(state.isLocating, isFalse);
    expect(find.text('Try again'), findsOneWidget);
    expect(find.textContaining('Could not obtain a location.'), findsOneWidget);
    platform.serviceEnabled = false;
    platform.positionResults.add(
      () => throw const LocationServiceDisabledException(),
    );
    await tester.tap(find.text('Try again'));
    await tester.pumpAndSettle();
    expect(state.disabled, isTrue);
    expect(state.error, isNull);
  });

  testWidgets('Service settings resume location acquisition', (tester) async {
    platform.serviceEnabled = false;
    platform.positionResults.add(
      () => throw const LocationServiceDisabledException(),
    );
    await openDialog(tester);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Settings'));
    await tester.pump();
    expect(platform.locationSettingsRequests, 1);
    platform.serviceEnabled = true;
    platform.permission = LocationPermission.deniedForever;
    final state = tester.state<SendLocationDialogState>(
      find.byType(SendLocationDialog),
    );
    state.didChangeAppLifecycleState(AppLifecycleState.resumed);
    await tester.pumpAndSettle();
    expect(state.disabled, isFalse);
    expect(state.denied, isTrue);
    await tester.tap(find.text('Settings'));
    await tester.pump();
    expect(platform.appSettingsRequests, 1);
  });

  testWidgets(
    'Dismissal during a location check does not update disposed state',
    (tester) async {
      final check = Completer<bool>();
      platform.serviceFuture = check.future;
      await openDialog(tester);
      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();
      check.complete(false);
      await tester.pump();
      expect(tester.takeException(), isNull);
      expect(find.byType(SendLocationDialog), findsNothing);
    },
  );

  testWidgets(
    'Sending failure preserves the location and allows another send',
    (tester) async {
      final position = testPosition();
      platform.positionResults.add(() => position);
      room.fail = true;
      await openDialog(tester);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Send'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Close'));
      await tester.pumpAndSettle();
      final state = tester.state<SendLocationDialogState>(
        find.byType(SendLocationDialog),
      );
      expect(state.position, same(position));
      expect(state.isSending, isFalse);
      expect(room.calls, 1);
      room.fail = false;
      await tester.tap(find.text('Send'));
      await tester.pumpAndSettle();
      expect(room.calls, 2);
      expect(room.uri, 'geo:31.2304,121.4737;u=20.0');
      expect(room.timestamp, position.timestamp);
      expect(room.body, contains('mlat=31.2304&mlon=121.4737'));
      expect(find.byType(SendLocationDialog), findsNothing);
    },
  );

  testWidgets('A null event ID is a failed send and keeps the dialog open', (
    tester,
  ) async {
    final position = testPosition();
    platform.positionResults.add(() => position);
    room.returnNull = true;
    await openDialog(tester);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Send'));
    await tester.pumpAndSettle();
    expect(find.text('Oops, something went wrong…'), findsOneWidget);
    await tester.tap(find.text('Close'));
    await tester.pumpAndSettle();
    final state = tester.state<SendLocationDialogState>(
      find.byType(SendLocationDialog),
    );
    expect(state.position, same(position));
    expect(state.isSending, isFalse);
    expect(room.calls, 1);
    room.returnNull = false;
    await tester.tap(find.text('Send'));
    await tester.pumpAndSettle();
    expect(room.calls, 2);
    expect(find.byType(SendLocationDialog), findsNothing);
  });

  testWidgets('Repeated send actions only send once', (tester) async {
    platform.positionResults.add(testPosition);
    room.pendingSend = Completer<EventId?>();
    await openDialog(tester);
    await tester.pumpAndSettle();
    final state = tester.state<SendLocationDialogState>(
      find.byType(SendLocationDialog),
    );
    final send = state.sendAction();
    await state.sendAction();
    expect(room.calls, 1);
    room.pendingSend!.complete(EventId('location-event'));
    await tester.pumpAndSettle();
    await send;
    expect(find.byType(SendLocationDialog), findsNothing);
  });
}
