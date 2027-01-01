// SPDX-FileCopyrightText: 2019-Present Christian Kußowski
// SPDX-FileCopyrightText: 2019-Present Contributors to FluffyChat
//
// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:async';

import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:fluffychat/l10n/l10n.dart';
import 'package:fluffychat/pages/chat/events/map_bubble.dart';
import 'package:fluffychat/utils/localized_exception_extension.dart';
import 'package:fluffychat/utils/location_for_sharing.dart';
import 'package:fluffychat/widgets/adaptive_dialogs/adaptive_dialog_action.dart';
import 'package:fluffychat/widgets/future_loading_dialog.dart';
import 'package:flutter/foundation.dart';
import 'package:geolocator/geolocator.dart';
import 'package:material_ui/material_ui.dart';
import 'package:matrix/matrix.dart';

class SendLocationDialog extends StatefulWidget {
  final Room room;

  const SendLocationDialog({required this.room, super.key});

  @override
  SendLocationDialogState createState() => SendLocationDialogState();
}

class SendLocationDialogState extends State<SendLocationDialog>
    with WidgetsBindingObserver {
  bool disabled = false;
  bool denied = false;
  bool isSending = false;
  bool isLocating = false;
  bool isLastKnown = false;
  bool _retryOnResume = false;
  Position? position;
  Object? error;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    requestLocation();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed && _retryOnResume) {
      _retryOnResume = false;
      requestLocation();
    }
  }

  Future<void> requestLocation() async {
    if (!mounted || isLocating || isSending) return;
    setState(() {
      isLocating = true;
      disabled = false;
      denied = false;
      error = null;
      position = null;
      isLastKnown = false;
    });
    try {
      final location = await getLocationForSharing();
      if (!mounted) return;
      setState(() {
        position = location.position;
        isLastKnown = location.isLastKnown;
      });
    } on LocationServiceDisabledException {
      if (mounted) setState(() => disabled = true);
    } on PermissionDeniedException {
      if (mounted) setState(() => denied = true);
    } catch (e) {
      if (mounted) setState(() => error = e);
    } finally {
      if (mounted) setState(() => isLocating = false);
    }
  }

  Future<void> openSettings() async {
    _retryOnResume = true;
    try {
      final opened = disabled
          ? await Geolocator.openLocationSettings()
          : await Geolocator.openAppSettings();
      if (!opened) _retryOnResume = false;
    } catch (e) {
      _retryOnResume = false;
      if (mounted) {
        setState(() {
          disabled = false;
          denied = false;
          error = e;
        });
      }
    }
  }

  Future<void> sendAction() async {
    final currentPosition = position;
    if (isSending || currentPosition == null) return;
    setState(() => isSending = true);
    final body =
        'https://www.openstreetmap.org/?mlat=${currentPosition.latitude}&mlon=${currentPosition.longitude}#map=16/${currentPosition.latitude}/${currentPosition.longitude}';
    final uri =
        'geo:${currentPosition.latitude},${currentPosition.longitude};u=${currentPosition.accuracy}';
    final result = await showFutureLoadingDialog(
      context: context,
      exceptionContext: ExceptionContext.sendLocation,
      future: () async {
        final eventId = await widget.room.sendLocation(
          body,
          uri,
          ts: currentPosition.timestamp,
        );
        if (eventId == null) {
          throw StateError('The location message was not sent.');
        }
        return eventId;
      },
    );
    if (!mounted) return;
    if (result.isError) {
      setState(() => isSending = false);
      return;
    }
    Navigator.of(context, rootNavigator: false).pop();
  }

  @override
  Widget build(BuildContext context) {
    Widget contentWidget;
    if (position != null) {
      contentWidget = SingleChildScrollView(
        child: Column(
          mainAxisSize: .min,
          children: [
            SizedBox(
              width: 280,
              height: 240,
              child: MapBubble(
                latitude: position!.latitude,
                longitude: position!.longitude,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              '${position!.latitude.toStringAsFixed(6)}, ${position!.longitude.toStringAsFixed(6)}',
            ),
            if (isLastKnown) ...[
              const SizedBox(height: 8),
              Text(L10n.of(context).locationLastKnownNotice),
            ],
          ],
        ),
      );
    } else if (disabled) {
      contentWidget = Text(L10n.of(context).locationDisabledNotice);
    } else if (denied) {
      contentWidget = Text(L10n.of(context).locationPermissionDeniedNotice);
    } else if (error != null) {
      contentWidget = Text(
        error is TimeoutException
            ? L10n.of(context).locationTimeoutNotice
            : L10n.of(context).errorObtainingLocation(error.toString()),
      );
    } else {
      contentWidget = Row(
        mainAxisSize: .min,
        mainAxisAlignment: .center,
        children: [
          const CupertinoActivityIndicator(),
          const SizedBox(width: 12),
          Text(L10n.of(context).obtainingLocation),
        ],
      );
    }
    return AlertDialog.adaptive(
      title: Text(L10n.of(context).shareLocation),
      content: contentWidget,
      actions: [
        AdaptiveDialogAction(
          onPressed: isSending
              ? null
              : Navigator.of(context, rootNavigator: false).pop,
          child: Text(L10n.of(context).cancel),
        ),
        if ((disabled || denied) &&
            !kIsWeb &&
            (defaultTargetPlatform == TargetPlatform.android ||
                defaultTargetPlatform == TargetPlatform.iOS))
          AdaptiveDialogAction(
            onPressed: openSettings,
            child: Text(L10n.of(context).settings),
          ),
        if (!isLocating)
          AdaptiveDialogAction(
            onPressed: isSending ? null : requestLocation,
            child: Text(L10n.of(context).tryAgain),
          ),
        if (position != null)
          AdaptiveDialogAction(
            onPressed: isSending ? null : sendAction,
            child: Text(L10n.of(context).send),
          ),
      ],
    );
  }
}
