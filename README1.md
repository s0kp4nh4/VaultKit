# Vaultkit — Architecture

Vaultkit is a Flutter password-vault app backed by a small Java CLI prototype (`vaultkit/`).
Everything is encrypted and stored locally; the master password never leaves the device.

## 1. High-level diagram

```mermaid
flowchart TD
    subgraph UI["Presentation (lib/ui)"]
        APP["VaultkitApp / app.dart<br/>status-driven root + ThemeMode"]
        SPL["SplashScreen"]
        CREATE["CreateVaultScreen"]
        UNLOCK["UnlockScreen"]
        HOME["VaultHomeScreen<br/>Vault / Files / Settings tabs"]
        DETAIL["EntryDetailScreen"]
        EDIT["AddEditEntryScreen"]
        GEN["PasswordGeneratorSheet"]
        SET["SettingsScreen"]
        FILES["FilesPlaceholder"]
    end

    subgraph STATE["State (lib/state) — ChangeNotifier"]
        VC["VaultController<br/>status, entries, auth, CRUD, lock timer"]
        SC["SettingsController"]
        BIO["BiometricService"]
    end

    subgraph CORE["Core (lib/core)"]
        REPO["VaultRepository<br/>create / unlock / load / save"]
        CIPHER["Cipher (AesGcmCipher)"]
        DERIV["KeyDeriver (Pbkdf2KeyDeriver)"]
        STORE["SecureStore (DeviceSecureStore)"]
        MODELS["Vault / Entry models"]
        GENP["PasswordGenerator"]
        FILE["ChunkedFileCipher"]
    end

    subgraph GUARD["Security (lib/ui/security)"]
        SG["SecurityGuard<br/>auto-lock + app-switcher cover"]
        CG["ClipboardGuard<br/>auto-clearing clipboard"]
    end

    subgraph DISK["Device storage"]
        VKV["vault.vkv<br/>encrypted JSON vault"]
        KEY["Secure storage<br/>salt + wrapped vault key"]
    end

    UI --> STATE
    APP --> SPL & CREATE & UNLOCK & HOME
    HOME --> DETAIL & EDIT & SET & FILES
    EDIT --> GEN
    VC --> REPO
    VC --> BIO
    REPO --> CIPHER & DERIV & STORE & MODELS
    REPO --> VKV
    REPO --> KEY
    CIPHER --> FILE
    APP --> SG
    UI --> CG
```

### ASCII view

```
                     ┌──────────────────────────────┐
                     │          VaultkitApp         │
                     │  MaterialApp + ThemeMode     │
                     │  home = f(vault.status)      │
                     └──────────────┬───────────────┘
                                    │ Provider (VaultController, SettingsController)
        loading ──► SplashScreen    │
        noVault ──► CreateVaultScreen
        locked  ──► UnlockScreen    ├─► SecurityGuard (auto-lock, app-switcher cover)
        unlocked ─► VaultHomeScreen ┘
                         │
        ┌────────────────┼──────────────────┐
        │                │                  │
     Vault tab       Files tab         Settings tab
   search / star   FilesPlaceholder   SettingsScreen
   EntryCard list
        │
        ├─► EntryDetailScreen ─► AddEditEntryScreen ─► PasswordGeneratorSheet
        └─► FloatingActionButton ─► AddEditEntryScreen

   UI  ──read/watch──►  VaultController  ──►  VaultRepository
                                                ├─ KeyDeriver (PBKDF2)  → KEK
                                                ├─ Cipher (AES-GCM)    → wrap/unwrap vault key
                                                ├─ SecureStore         → salt + wrapped key
                                                ├─ Vault / Entry JSON  → vault.vkv (atomic rename)
                                                └─ ChunkedFileCipher   → encrypted files (future)
```

## 2. Layers

### Presentation (`lib/ui`)
- **`app.dart` — `VaultkitApp`**: owns the `MaterialApp`, theme mode (light/dark), the
  navigator key and `SecurityGuard`. The `home` widget is chosen from `VaultController.status`:
  - `loading` → `SplashScreen` ("PRIVATE BY DESIGN")
  - `noVault` → `CreateVaultScreen` (master password + confirm + strength meter, min 8 chars)
  - `locked` → `UnlockScreen` (password, optional biometrics button)
  - `unlocked` → `VaultHomeScreen`
  When the status becomes `locked`, all pushed routes/dialogs are popped so no entry screen
  stays open behind the lock.
- **`vault/vault_home_screen.dart`**: shell with `NavigationBar` (Vault, Files, Settings) and the
  Add FAB. Vault tab has live search, All/Favorites chips, empty states, and a list of
  `EntryCard`s (tap to open, copy icon to copy password).
- **`lock/`**: vault creation and unlock screens with inline validation, busy spinners and
  user-readable errors (`friendlyError`).
- **`entry/`**: `EntryDetailScreen` (reveal/copy password and username, strength bar, copy website
  link, favorite star, edit, delete with confirmation) and `PasswordGeneratorSheet` (length 8–32
  slider, Uppercase/Lowercase/Digits/Symbols chips, Generate, Use password).
- **`add_edit_entry/`**: add/edit form; opens the generator sheet when no custom `onGenerate`
  callback is supplied.
- **`settings/`**: auto-lock choice, biometric toggle, dark theme switch.
- **`security/security_guard.dart`**: listens to lifecycle and activity; locks after the
  configured idle delay or when the app leaves the foreground, and covers the UI in the
  app switcher (unless a biometric prompt is active).
- **`security/clipboard_guard.dart`**: copies secrets and clears the clipboard after a delay.
- **`widgets/` & `theme/`**: shared Material 3 theme (indigo seed), `PasswordField`,
  `StrengthBar`, `EntryCard`, `ConfirmDialog`, `SecurityNote`, strength colours.

### State (`lib/state`)
- **`VaultController`** (single source of truth): `status`, `entries` (filtered view),
  `totalCount`, `favoritesOnly`, `biometricEnabled`, `authenticating`; actions `init`,
  `createVault`, `unlock`, `unlockWithBiometrics`, `lock`, `setBiometric`, `addEntry`,
  `updateEntry`, `deleteEntry`, `search`, `filterFavorites`, `findEntry`, `touch`, `dispose`.
  Mutations are serialized through a queue, persisted after each change, and the in-memory
  vault key is zeroed on `lock()`/`dispose()`.
- **`SettingsController`**: persists auto-lock duration via `SecureStore`.
- **`BiometricService`**: thin wrapper over `local_auth` (availability + prompt).

### Core (`lib/core`)
- **`vault_repository.dart`**: the only code that touches the vault file.
  - `create(password)`: random 16-byte salt + random 32-byte vault key, derive KEK with
    PBKDF2-HMAC-SHA256, wrap the vault key with AES-GCM, save an empty vault, store
    `{salt, key}` under `vault_key_data` in secure storage.
  - `unlock(password)`: derive KEK from stored salt, unwrap vault key (wrong password ⇒
    `InvalidPasswordException`), decrypt `vault.vkv`.
  - `load(key)`: used after biometric unlock where the saved vault key is used directly.
  - `save(vault, key)`: encrypt JSON, write `vault.vkv.tmp` with flush, then atomic rename.
- **`key_deriver.dart`**: PBKDF2-HMAC-SHA256, 600,000 iterations by default.
- **`aes_gcm_cipher.dart` / `cipher.dart` / `crypto_interfaces.dart`**: AES-256-GCM
  authenticated encryption with random nonces.
- **`chunked_file_cipher.dart`**: streaming file encryption format — 42-byte header
  (`VKLK | version | kind | salt | chunk size | file id`), wrapped-key record, sealed chunks
  with a type/length prefix and per-chunk AAD (`fileId || index || type`), and an encrypted
  footer with the SHA-256 of the content to detect truncation/reordering/tampering.
  Writes to `.part` then renames.
- **`hash_util.dart`**: streaming SHA-256 helpers.
- **`models.dart`**: immutable `Vault` (add/update/remove/search) and `Entry`
  (name, username, password, website, notes, favorite, timestamps) with JSON codecs.
- **`password_generator.dart`**: OS-backed random password and passphrase generation,
  plus `checkStrength` returning `PasswordStrength.weak/medium/strong`.
- **`exceptions.dart`**: `InvalidPasswordException`, `TamperedDataException`,
  `CorruptedVaultException`, `VaultMissingException`.
- **`secure_store.dart`**: `SecureStore` abstraction and `DeviceSecureStore`
  (`flutter_secure_storage`).

### On-device storage
- `ApplicationSupportDirectory/vault.vkv` — JSON vault encrypted with the vault key.
- Platform secure storage (`flutter_secure_storage`) — `vault_key_data` (salt + wrapped key),
  `biometric_vault_key` (optional saved vault key for biometric unlock), `auto_lock`.

## 3. Key flows

### Creating a vault
```
CreateVaultScreen ──password──► VaultController.createVault
      │ validate length ≥ 8
      ▼
VaultRepository.create
  salt ← random(16); vaultKey ← random(32)
  KEK = PBKDF2(password, salt)
  wrapped = AES-GCM.encrypt(vaultKey, KEK)
  save(empty vault, vaultKey) → vault.vkv
  secureStorage["vault_key_data"] = {salt, wrapped}
  zero KEK
      ▼
Vault("unlocked") → VaultHomeScreen
```

### Unlocking
```
UnlockScreen ──password──► VaultController.unlock ─► VaultRepository.unlock
  read {salt, wrapped} → KEK = PBKDF2(password, salt)
  vaultKey = AES-GCM.decrypt(wrapped, KEK)   (failure → InvalidPasswordException)
  JSON = AES-GCM.decrypt(vault.vkv, vaultKey)
      ▼
Vault("unlocked")   (or "Use biometrics": local_auth prompt → load with saved key)
```

### Saving an entry
```
AddEditEntryScreen ──► VaultController.addEntry/updateEntry
  immutable Vault update ─► VaultRepository.save (encrypt → .tmp → rename)
  notifyListeners() ─► search/favorites view rebuilds ─► SnackBar confirmation
```

### Locking
```
User locks / idle timeout / app background / biometric prompt
  ▼
VaultController.lock: zero key, clear vault + query + filter, status = locked
  ▼
VaultkitApp listener pops all routes → UnlockScreen
SecurityGuard covers the app-switcher snapshot
```

## 4. Java CLI prototype (`vaultkit/`)
A parallel, self-contained Java implementation of the vault core used for learning/tests:
- `service/VaultService` — vault operations over an encrypted file.
- `generator/` — `PasswordGenerator` with `RandomPasswordStrategy` and `PassphraseStrategy`.
- `util/DataDirectory` — resolves the data directory.
- `ui/Main` — menu-driven CLI (including password generation).
- `SelfTest` — standalone test runner (`javac`/`java`, 95 assertions passing).

## 5. Project layout

```
lib/
  main.dart                 app bootstrap (controllers + VaultkitApp)
  main_member_b.dart        alternate entry point → main.dart
  core/                     crypto, repository, models, generator, store
  state/                    VaultController, SettingsController, biometrics
  ui/
    app.dart                root widget & navigation switch
    theme/                  Material 3 theme + strength colours
    widgets/                PasswordField, StrengthBar, EntryCard, dialogs, notes
    splash/ lock/           splash, create vault, unlock
    vault/ entry/           home shell, entry detail, generator sheet
    add_edit_entry/ settings/ security/ files/
  dev_stubs/                temporary stubs from early development
test/
  crypto/                   PBKDF2, AES-GCM, envelope, chunked files, hashing, repository
  state/                    VaultController tests
  widget_test.dart          splash, strength bar, generator sheet
vaultkit/                   Java CLI implementation + SelfTest
.github/workflows/ci.yml    flutter pub get → flutter analyze → flutter test
```

## 6. Build, test and run

```bash
flutter pub get
flutter analyze
flutter test                 # 115 tests

flutter run -d emulator-5554 -t lib/main.dart

# Java CLI prototype (run from the vaultkit/ folder)
cd vaultkit
javac -d out (Get-ChildItem -Recurse src/main -Filter *.java).FullName
javac -cp out -d out-test (Get-ChildItem -Recurse src/test -Filter *.java).FullName
java -cp "out;out-test" vaultkit.SelfTest
```

CI runs `flutter analyze` and `flutter test` on every pull request and on pushes to `main`.
