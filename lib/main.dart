import 'dart:async';
import 'dart:io';

import 'package:material_ui/material_ui.dart';
import 'package:path_provider/path_provider.dart';
import 'package:provider/provider.dart';

import 'core/aes_gcm_cipher.dart';
import 'core/key_deriver.dart';
import 'core/secure_store.dart';
import 'core/vault_repository.dart';
import 'state/biometric_service.dart';
import 'state/settings_controller.dart';
import 'state/theme_controller.dart';
import 'state/vault_controller.dart';
import 'ui/app.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  const store = DeviceSecureStore();
  final dir = await getApplicationSupportDirectory();
  final vault = VaultController(
    VaultRepository(
      file: File('${dir.path}/vault.vkv'),
      cipher: AesGcmCipher(),
      deriver: Pbkdf2KeyDeriver(),
      store: store,
    ),
    store,
    DeviceBiometricService(),
  );
  final settings = SettingsController(store);
  unawaited(vault.init());
  unawaited(settings.load());
  runApp(
    MultiProvider(
      providers: [
        ChangeNotifierProvider.value(value: vault),
        ChangeNotifierProvider.value(value: settings),
        ChangeNotifierProvider(create: (_) => ThemeController()),
      ],
      child: const VaultkitApp(),
    ),
  );
}
