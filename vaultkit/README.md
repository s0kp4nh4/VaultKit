# Vaultkit: crypto core (Java 17+)

Terminal password vault + file locker, built only on `javax.crypto` / `java.security`. No external libraries.

## Build and run

```bash
# compile
mkdir -p out && javac -d out $(find src/main -name '*.java')       # Windows: see note below

# run (vault stored in ~/.vaultkit, or pass a folder as the first argument)
java -cp out vaultkit.ui.Main

# tests (plain Java, no JUnit needed)
mkdir -p out-test && javac -cp out -d out-test src/test/java/vaultkit/SelfTest.java
java -cp out:out-test vaultkit.SelfTest                              # Windows: use ; instead of :
```

Windows (PowerShell) compile: `javac -d out (Get-ChildItem -Recurse src/main -Filter *.java).FullName`

## Packages

| Package | Classes |
|---|---|
| `crypto` | `KeyDeriver` (PBKDF2-HMAC-SHA256), `AesGcmService` (AES-256-GCM), `HashService` (SHA-256), `ChunkCipher`, `TextCipher` |
| `file` | `FileEncryptor`, `FileDecryptor`, `FolderZipper`, `ProgressListener`, `DecryptResult` |
| `domain` | `VaultItem` (abstract), `LoginEntry`, `SecureNote`, `CardEntry`, `VaultItemFactory`, `Vault` |
| `storage` | `VaultRepository` (interface), `EncryptedFileVaultRepository` |
| `service` | `VaultService` (open/lock, add/remove, search, change master password) |
| `generator` | `PasswordGenerator`, `GenerationStrategy` (interface), `RandomPasswordStrategy`, `PassphraseStrategy` |
| `exception` | `InvalidMasterPasswordException`, `TamperedFileException`, `CorruptedVaultException` |
| `util` | `DataDirectory` (default `~/.vaultkit`); crypto helpers live in `crypto` |
| `ui` | `Main`, `Terminal`, `ConsoleProgressBar` |

## How the security works

- **Key from password:** PBKDF2-HMAC-SHA256, 600,000 iterations, random 16-byte salt. The password is never used as the key.
- **Encryption:** AES-256-GCM with a fresh random 12-byte IV for every encryption.
- **Envelope encryption (files):** a random key per file encrypts the data; only that 32-byte key is wrapped by the password-derived key.
- **Chunked streaming:** 1 MiB chunks, so memory stays constant (tested: 400 MB file with a 48 MB heap).
- **Tamper detection:** each chunk's authenticated data (AAD) is `fileId || chunkIndex || type`. Flipped bytes, swapped/removed chunks, a missing last chunk, appended data and header edits are all rejected.
- **Integrity footer:** an encrypted SHA-256 of the whole plaintext is checked against the restored data.
- **No partial output:** decryption writes to a temp file and publishes it only after everything verified.
- **Vault file:** one AES-GCM encrypted file with a new salt and IV on every save. Changing the master password re-encrypts it.
- **Password generator:** `SecureRandom`; either a 20-character password with one character from every class, or a 5-word passphrase (menu option 4).

## Known limits (good to mention in your report)

- Java `String` cannot be wiped, so secrets are only partly wiped from memory (`char[]` and `byte[]` are cleared where possible).
- A wrong password and a modified header look the same to AES-GCM, so the message says "wrong password or modified".
- Not included yet: auto-lock, clipboard clearing, attachments, backup/export, undo/redo, settings.
