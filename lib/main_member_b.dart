// Member B's test entry point: flutter run -t lib/main_member_b.dart
import 'dart:io';

import 'package:material_ui/material_ui.dart';
import 'package:path_provider/path_provider.dart';
import 'package:provider/provider.dart';

import 'core/secure_store.dart';
import 'core/vault_repository.dart';
import 'dev_stubs/dev_crypto.dart';
import 'dev_stubs/dev_screens.dart';
import 'state/biometric_service.dart';
import 'state/settings_controller.dart';
import 'state/vault_controller.dart';
import 'ui/security/security_guard.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  const store = DeviceSecureStore();
  final dir = await getApplicationSupportDirectory();
  final vault = VaultController(
    VaultRepository(
      file: File('${dir.path}/vault.vkv'),
      cipher: DevCipher(), // Replace with AesGcmCipher.
      deriver: DevKeyDeriver(), // Replace with A's KeyDeriver.
      store: store,
    ),
    store,
    DeviceBiometricService(),
  );
  final settings = SettingsController(store);
  await settings.load();
  await vault.init();
  runApp(MultiProvider(
    providers: [
      ChangeNotifierProvider.value(value: vault),
      ChangeNotifierProvider.value(value: settings),
    ],
    child: const App(),
  ));
}

class App extends StatefulWidget {
  const App({super.key});

  @override
  State<App> createState() => _AppState();
}

class _AppState extends State<App> {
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
        navigatorKey: _navigator,
        themeMode: _theme,
        theme: ThemeData(colorSchemeSeed: Colors.indigo),
        darkTheme: ThemeData(
            colorSchemeSeed: Colors.indigo, brightness: Brightness.dark),
        builder: (context, child) => SecurityGuard(
          vault: _vault,
          settings: context.read<SettingsController>(),
          child: child!,
        ),
        home: Consumer<VaultController>(
          builder: (_, vault, _) => vault.status == VaultStatus.unlocked
              ? DevHome(
                  onDarkTheme: (dark) => setState(() =>
                      _theme = dark ? ThemeMode.dark : ThemeMode.light))
              : const DevLockScreen(),
        ),
      );
}
