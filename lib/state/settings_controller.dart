import 'package:flutter/foundation.dart';

import '../core/secure_store.dart';

enum AutoLock {
  immediately('Immediately on background', Duration.zero),
  seconds30('30 seconds', Duration(seconds: 30)),
  minute1('1 minute', Duration(minutes: 1)),
  minutes5('5 minutes', Duration(minutes: 5));

  const AutoLock(this.label, this.delay);
  final String label;
  final Duration delay;
}

class SettingsController extends ChangeNotifier {
  SettingsController(this._store);
  final SecureStore _store;
  static const _key = 'auto_lock';

  AutoLock autoLock = AutoLock.immediately;

  Future<void> load() async {
    final saved = await _store.read(_key);
    autoLock = AutoLock.values.firstWhere((a) => a.name == saved,
        orElse: () => AutoLock.immediately);
    notifyListeners();
  }

  Future<void> setAutoLock(AutoLock value) async {
    autoLock = value;
    notifyListeners();
    await _store.write(_key, value.name);
  }
}
