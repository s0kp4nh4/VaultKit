import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../state/settings_controller.dart';
import '../state/vault_controller.dart';
import 'lock/create_vault_screen.dart';
import 'lock/unlock_screen.dart';
import 'security/security_guard.dart';
import 'splash/splash_screen.dart';
import 'theme/app_theme.dart';
import 'vault/vault_home_screen.dart';

/// The app shell: chooses the splash, create, unlock, or vault screen from
/// the controller status, keeps theme mode, and closes routes when locked.
class VaultkitApp extends StatefulWidget {
  const VaultkitApp({super.key});

  @override
  State<VaultkitApp> createState() => _VaultkitAppState();
}

class _VaultkitAppState extends State<VaultkitApp> {
  final _navigator = GlobalKey<NavigatorState>();
  ThemeMode _theme = ThemeMode.system;
  late final VaultController _vault = context.read<VaultController>();

  @override
  void initState() {
    super.initState();
    _vault.addListener(_onVaultChanged);
  }

  // Close every screen and dialog when the vault locks.
  void _onVaultChanged() {
    if (_vault.status == VaultStatus.locked) {
      _navigator.currentState?.popUntil((r) => r.isFirst);
    }
  }

  @override
  void dispose() {
    _vault.removeListener(_onVaultChanged);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => MaterialApp(
        title: 'Vaultkit',
        debugShowCheckedModeBanner: false,
        navigatorKey: _navigator,
        themeMode: _theme,
        theme: VaultkitTheme.light(),
        darkTheme: VaultkitTheme.dark(),
        builder: (context, child) => SecurityGuard(
          vault: _vault,
          settings: context.read<SettingsController>(),
          child: child!,
        ),
        home: Consumer<VaultController>(
          builder: (_, vault, _) => switch (vault.status) {
            VaultStatus.loading => const SplashScreen(),
            VaultStatus.noVault => const CreateVaultScreen(),
            VaultStatus.locked => const UnlockScreen(),
            VaultStatus.unlocked => VaultHomeScreen(
                onDarkTheme: (dark) => setState(
                  () => _theme = dark ? ThemeMode.dark : ThemeMode.light,
                ),
              ),
          },
        ),
      );
}
