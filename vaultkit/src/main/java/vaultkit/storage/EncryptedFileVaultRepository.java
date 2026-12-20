package vaultkit.storage;

import vaultkit.crypto.AesGcmService;
import vaultkit.crypto.KeyDeriver;
import vaultkit.domain.Vault;
import vaultkit.exception.CorruptedVaultException;
import vaultkit.exception.InvalidMasterPasswordException;
import vaultkit.exception.TamperedFileException;

import javax.crypto.SecretKey;
import java.io.IOException;
import java.io.OutputStream;
import java.nio.ByteBuffer;
import java.nio.file.AtomicMoveNotSupportedException;
import java.nio.file.Files;
import java.nio.file.Path;
import java.nio.file.StandardCopyOption;
import java.nio.file.attribute.PosixFilePermissions;
import java.util.Arrays;

/**
 * Stores the whole vault in one AES-256-GCM encrypted file.
 *
 * <pre>
 *   "VKVT" | version(1) | salt(16) | IV(12) + ciphertext + tag(16)      (the first 21 bytes are the AAD)
 * </pre>
 *
 * Every save uses a new random salt and IV. Changing the master password is just load() + save() with the new one.
 */
public final class EncryptedFileVaultRepository implements VaultRepository {
    private static final byte[] MAGIC = {'V', 'K', 'V', 'T'};
    private static final byte VERSION = 1;
    private static final int HEADER_SIZE = MAGIC.length + 1 + KeyDeriver.SALT_LENGTH;

    private final Path file;

    public EncryptedFileVaultRepository(Path file) {
        this.file = file;
    }

    @Override
    public boolean exists() {
        return Files.isRegularFile(file);
    }

    @Override
    public void save(Vault vault, char[] masterPassword) throws IOException {
        byte[] salt = KeyDeriver.newSalt();
        byte[] header = ByteBuffer.allocate(HEADER_SIZE).put(MAGIC).put(VERSION).put(salt).array();
        SecretKey key = KeyDeriver.derive(masterPassword, salt);

        byte[] plain = vault.serialize();
        byte[] sealed;
        try {
            sealed = AesGcmService.encrypt(key, plain, header);
        } finally {
            Arrays.fill(plain, (byte) 0);
        }

        Path absolute = file.toAbsolutePath();
        Files.createDirectories(absolute.getParent());
        Path temp = absolute.resolveSibling(absolute.getFileName() + ".tmp");
        try (OutputStream out = Files.newOutputStream(temp)) {
            out.write(header);
            out.write(sealed);
        }
        restrictToOwner(temp);
        try {
            Files.move(temp, absolute, StandardCopyOption.ATOMIC_MOVE, StandardCopyOption.REPLACE_EXISTING);
        } catch (AtomicMoveNotSupportedException e) {
            Files.move(temp, absolute, StandardCopyOption.REPLACE_EXISTING);
        }
    }

    @Override
    public Vault load(char[] masterPassword)
            throws IOException, InvalidMasterPasswordException, CorruptedVaultException {
        byte[] data = Files.readAllBytes(file);
        int minimum = HEADER_SIZE + AesGcmService.IV_LENGTH + AesGcmService.TAG_LENGTH;
        if (data.length < minimum || !Arrays.equals(Arrays.copyOfRange(data, 0, MAGIC.length), MAGIC)) {
            throw new CorruptedVaultException("This is not a Vaultkit vault file");
        }
        if (data[MAGIC.length] != VERSION) {
            throw new CorruptedVaultException("Unsupported vault version " + data[MAGIC.length]);
        }
        byte[] header = Arrays.copyOfRange(data, 0, HEADER_SIZE);
        byte[] salt = Arrays.copyOfRange(data, MAGIC.length + 1, HEADER_SIZE);
        byte[] sealed = Arrays.copyOfRange(data, HEADER_SIZE, data.length);

        SecretKey key = KeyDeriver.derive(masterPassword, salt);
        byte[] plain;
        try {
            plain = AesGcmService.decrypt(key, sealed, header);
        } catch (TamperedFileException e) {
            throw new InvalidMasterPasswordException("Wrong master password, or the vault file was modified");
        }
        try {
            return Vault.deserialize(plain);
        } catch (RuntimeException e) {
            throw new CorruptedVaultException("The vault decrypted, but its contents are unreadable", e);
        } finally {
            Arrays.fill(plain, (byte) 0);
        }
    }

    private static void restrictToOwner(Path path) {
        try {
            Files.setPosixFilePermissions(path, PosixFilePermissions.fromString("rw-------"));
        } catch (UnsupportedOperationException | IOException ignored) {
            // Windows: the profile folder is already private to the user
        }
    }
}
