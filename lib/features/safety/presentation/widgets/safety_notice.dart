import 'dart:async';

import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';

import '../../../../core/extensions/context_extensions.dart';

/// Says how a report or a block went. Take it before waiting for the answer:
/// whoever asked may be gone by then.
class SafetyNotice {
  SafetyNotice.of(BuildContext context)
    : _messenger = ScaffoldMessenger.of(context),
      _navigator = Navigator.of(context, rootNavigator: true),
      _close = context.l10n.close,
      _onSheet = ModalRoute.of(context) is PopupRoute;

  final ScaffoldMessengerState _messenger;
  final NavigatorState _navigator;
  final String _close;
  final bool _onSheet;

  /// [stays]: the screen that asked stays open. If it is a sheet, it would
  /// cover a snack bar, so the notice goes on top of it.
  void show(String text, {required bool stays}) {
    if (!stays || !_onSheet) {
      _messenger
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(content: Text(text), behavior: SnackBarBehavior.floating),
        );
      return;
    }
    if (!_navigator.mounted) return;
    unawaited(
      showCupertinoDialog<void>(
        context: _navigator.context,
        builder: (context) => CupertinoAlertDialog(
          content: Text(text),
          actions: [
            CupertinoDialogAction(
              onPressed: () => Navigator.of(context).pop(),
              child: Text(_close),
            ),
          ],
        ),
      ),
    );
  }
}
