import 'dart:async';

import 'package:material_symbols_icons/symbols.dart';
import 'package:material_ui/material_ui.dart';

import '../../state/settings_controller.dart';
import '../../state/vault_controller.dart';

/// Auto-lock (task 7.2) and app switcher cover (task 7.8). Wraps the whole app.
class SecurityGuard extends StatefulWidget {
  const SecurityGuard({
    super.key,
    required this.vault,
    required this.settings,
    required this.child,
  });

  final VaultController vault;
  final SettingsController settings;
  final Widget child;

  @override
  State<SecurityGuard> createState() => _SecurityGuardState();
}

class _SecurityGuardState extends State<SecurityGuard>
    with WidgetsBindingObserver {
  Timer? _idle;
  DateTime? _leftAt;
  bool _covered = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    widget.vault.addListener(_restartTimer);
    widget.settings.addListener(_restartTimer);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    widget.vault.removeListener(_restartTimer);
    widget.settings.removeListener(_restartTimer);
    _idle?.cancel();
    super.dispose();
  }

  // Runs on touch, typing in the entry form, and vault or settings changes.
  void _restartTimer() {
    _idle?.cancel();
    final delay = widget.settings.autoLock.delay;
    if (delay > Duration.zero) _idle = Timer(delay, widget.vault.lock);
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (widget.vault.authenticating) return;
    setState(() => _covered = state != AppLifecycleState.resumed);
    final delay = widget.settings.autoLock.delay;
    switch (state) {
      case AppLifecycleState.hidden:
      case AppLifecycleState.paused:
        _leftAt ??= DateTime.now();
        if (delay == Duration.zero) widget.vault.lock();
      case AppLifecycleState.resumed:
        final left = _leftAt;
        _leftAt = null;
        if (left != null && DateTime.now().difference(left) >= delay) {
          widget.vault.lock();
        }
      case AppLifecycleState.inactive:
      case AppLifecycleState.detached:
        break;
    }
  }

  @override
  Widget build(BuildContext context) => Listener(
    behavior: HitTestBehavior.translucent,
    onPointerDown: (_) => _restartTimer(),
    child: Stack(
      children: [
        widget.child,
        if (_covered)
          Positioned.fill(
            child: ColoredBox(
              color: Theme.of(context).colorScheme.surface,
              child: const Icon(Symbols.shield_lock_rounded, size: 72),
            ),
          ),
      ],
    ),
  );
}
