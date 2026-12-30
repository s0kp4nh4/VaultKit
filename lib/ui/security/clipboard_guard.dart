import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';

/// Task 5.9. Member C calls: ClipboardGuard.instance.copyPassword(context, pw)
class ClipboardGuard with WidgetsBindingObserver {
  ClipboardGuard._();
  static final instance = ClipboardGuard._();

  static const clearAfter = Duration(seconds: 30);
  String? _pending;
  DateTime? _deadline;
  Timer? _timer;
  bool _observing = false;

  Future<void> copyPassword(BuildContext context, String password) async {
    final messenger = ScaffoldMessenger.of(context);
    if (!_observing) {
      WidgetsBinding.instance.addObserver(this);
      _observing = true;
    }
    await Clipboard.setData(ClipboardData(text: password));
    _pending = password;
    _deadline = DateTime.now().add(clearAfter);
    _timer?.cancel();
    _timer = Timer(clearAfter, _clear);
    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: const Text('Password copied. Clears in 30s.'),
          action: SnackBarAction(label: 'Dismiss', onPressed: () {}),
          persist: false,
        ),
      );
  }

  Future<void> _clear() async {
    if (_pending == null) return;
    final data = await Clipboard.getData(Clipboard.kTextPlain);
    // Android blocks reading in the background: try again on resume.
    if (data == null) return;
    if (data.text == _pending) {
      await Clipboard.setData(const ClipboardData(text: ''));
    }
    _pending = null;
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed &&
        _deadline != null &&
        DateTime.now().isAfter(_deadline!)) {
      _clear();
    }
  }
}
