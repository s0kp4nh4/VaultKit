package vaultkit.file;

import java.nio.file.Path;

/**
 * Result of a successful decryption.
 *
 * @param output    where the file (or the folder) was restored
 * @param wasFolder true if the encrypted item was a folder
 * @param sha256    SHA-256 of the restored data, already verified against the digest stored at encryption time
 */
public record DecryptResult(Path output, boolean wasFolder, String sha256) {
}
