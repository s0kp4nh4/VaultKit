package vaultkit.file;

import vaultkit.crypto.AesGcmService;
import vaultkit.crypto.ChunkCipher;
import vaultkit.crypto.HashService;
import vaultkit.crypto.KeyDeriver;
import vaultkit.exception.InvalidMasterPasswordException;
import vaultkit.exception.TamperedFileException;

import javax.crypto.SecretKey;
import javax.crypto.spec.SecretKeySpec;
import java.io.BufferedInputStream;
import java.io.BufferedOutputStream;
import java.io.DataInputStream;
import java.io.EOFException;
import java.io.IOException;
import java.io.OutputStream;
import java.nio.ByteBuffer;
import java.nio.file.Files;
import java.nio.file.Path;
import java.nio.file.StandardCopyOption;
import java.security.MessageDigest;
import java.util.Arrays;
import java.util.Comparator;
import java.util.stream.Stream;

/**
 * Reverses {@link FileEncryptor}. Every chunk is authenticated before any of its bytes are written, the
 * stored SHA-256 footer is compared with the hash of what was restored, and the output only appears at its
 * final path once the whole file has been verified. A tampered, truncated, reordered or extended file
 * leaves nothing behind.
 */
public final class FileDecryptor {
    private final ProgressListener progress;

    public FileDecryptor() {
        this(ProgressListener.NONE);
    }

    public FileDecryptor(ProgressListener progress) {
        this.progress = progress == null ? ProgressListener.NONE : progress;
    }

    /**
     * @param output the restored file, or the folder to extract into if the encrypted item was a folder
     */
    public DecryptResult decrypt(Path input, Path output, char[] password)
            throws IOException, InvalidMasterPasswordException, TamperedFileException {
        long total = Files.size(input);
        try (DataInputStream in = new DataInputStream(new BufferedInputStream(Files.newInputStream(input)))) {
            // ---- header ----
            byte[] header = readExactly(in, FileEncryptor.HEADER_SIZE, "header");
            ByteBuffer hb = ByteBuffer.wrap(header);
            byte[] magic = new byte[FileEncryptor.MAGIC.length];
            hb.get(magic);
            if (!Arrays.equals(magic, FileEncryptor.MAGIC)) {
                throw new TamperedFileException("Not a Vaultkit encrypted file");
            }
            byte version = hb.get();
            if (version != FileEncryptor.VERSION) {
                throw new TamperedFileException("Unsupported file version " + version);
            }
            boolean folder = hb.get() == 1;
            byte[] salt = new byte[KeyDeriver.SALT_LENGTH];
            hb.get(salt);
            int chunkSize = hb.getInt();
            if (chunkSize < 1 || chunkSize > FileEncryptor.MAX_CHUNK_SIZE) {
                throw new TamperedFileException("Invalid chunk size in header");
            }
            byte[] fileId = new byte[FileEncryptor.FILE_ID_LENGTH];
            hb.get(fileId);

            // ---- wrapped file key (envelope encryption) ----
            int wrappedLength = readInt(in, "header");
            if (wrappedLength < AesGcmService.IV_LENGTH + AesGcmService.TAG_LENGTH || wrappedLength > 1024) {
                throw new TamperedFileException("Invalid key block in header");
            }
            byte[] wrappedKey = readExactly(in, wrappedLength, "header");
            SecretKey passwordKey = KeyDeriver.derive(password, salt);
            byte[] rawKey;
            try {
                rawKey = AesGcmService.decrypt(passwordKey, wrappedKey, header);
            } catch (TamperedFileException e) {
                throw new InvalidMasterPasswordException("Wrong password, or the file header was modified");
            }
            if (rawKey.length != 32) {
                throw new TamperedFileException("Invalid key block in header");
            }
            SecretKey fileKey = new SecretKeySpec(rawKey, "AES");
            Arrays.fill(rawKey, (byte) 0);
            ChunkCipher cipher = new ChunkCipher(fileKey, fileId);

            // ---- body: decrypt into a temp file, publish only after everything verified ----
            Path part = folder
                    ? Files.createTempFile("vaultkit-", ".zip")
                    : output.resolveSibling(output.getFileName() + ".part");
            try {
                String hex;
                try (OutputStream out = new BufferedOutputStream(Files.newOutputStream(part))) {
                    hex = readChunks(in, out, cipher, chunkSize, total);
                }
                if (folder) {
                    extractFolder(part, output);
                } else {
                    Files.move(part, output, StandardCopyOption.REPLACE_EXISTING);
                }
                return new DecryptResult(output, folder, hex);
            } finally {
                Files.deleteIfExists(part);   // no-op after a successful move
            }
        }
    }

    /** Unzips into a staging folder first, so a damaged archive never leaves half a folder behind. */
    private static void extractFolder(Path zipPart, Path output) throws IOException {
        Path target = output.toAbsolutePath().normalize();
        Path parent = target.getParent();
        if (parent != null) {
            Files.createDirectories(parent);
        }
        Path staged = Files.createTempDirectory(parent, ".vaultkit-unzip-");
        try {
            FolderZipper.unzip(zipPart, staged);
            if (!Files.exists(target)) {
                Files.move(staged, target);
                return;
            }
            try (Stream<Path> walk = Files.walk(staged)) {
                for (Path source : walk.sorted().toList()) {
                    if (source.equals(staged)) {
                        continue;
                    }
                    Path destination = target.resolve(staged.relativize(source).toString());
                    if (Files.isDirectory(source)) {
                        Files.createDirectories(destination);
                    } else {
                        Files.createDirectories(destination.getParent());
                        Files.move(source, destination, StandardCopyOption.REPLACE_EXISTING);
                    }
                }
            }
        } finally {
            deleteRecursively(staged);
        }
    }

    private static void deleteRecursively(Path dir) throws IOException {
        if (!Files.exists(dir)) {
            return;
        }
        try (Stream<Path> walk = Files.walk(dir)) {
            for (Path path : walk.sorted(Comparator.reverseOrder()).toList()) {
                Files.deleteIfExists(path);
            }
        }
    }

    private String readChunks(DataInputStream in, OutputStream out, ChunkCipher cipher, int chunkSize, long total)
            throws IOException, TamperedFileException {
        MessageDigest digest = HashService.sha256();
        long index = 0;
        long consumed = FileEncryptor.HEADER_SIZE;
        boolean sawLast = false;
        while (!sawLast) {
            int type = in.read();
            if (type == -1) {
                throw new TamperedFileException("File is truncated: the final chunk is missing");
            }
            if (type != ChunkCipher.DATA && type != ChunkCipher.LAST) {
                throw new TamperedFileException("Unexpected record in the data section");
            }
            byte[] sealed = readSealed(in, chunkSize);
            byte[] plain = cipher.open(index, (byte) type, sealed);
            out.write(plain);
            digest.update(plain);
            Arrays.fill(plain, (byte) 0);
            consumed += 1 + Integer.BYTES + sealed.length;
            progress.onProgress(Math.min(consumed, total), total);
            sawLast = type == ChunkCipher.LAST;
            index++;
        }

        int footerType = in.read();
        if (footerType == -1) {
            throw new TamperedFileException("File is truncated: the integrity footer is missing");
        }
        if (footerType != ChunkCipher.FOOTER) {
            throw new TamperedFileException("Unexpected record after the last chunk");
        }
        byte[] storedDigest = cipher.open(index, ChunkCipher.FOOTER, readSealed(in, chunkSize));
        byte[] actualDigest = digest.digest();
        if (!MessageDigest.isEqual(storedDigest, actualDigest)) {
            throw new TamperedFileException("SHA-256 mismatch: the restored data differs from the original");
        }
        if (in.read() != -1) {
            throw new TamperedFileException("Unexpected extra data at the end of the file");
        }
        progress.onProgress(total, total);
        return HashService.toHex(actualDigest);
    }

    private static byte[] readSealed(DataInputStream in, int chunkSize) throws IOException, TamperedFileException {
        int length = readInt(in, "chunk");
        int minimum = AesGcmService.IV_LENGTH + AesGcmService.TAG_LENGTH;
        int maximum = Math.max(chunkSize, 32) + minimum;   // a SHA-256 footer is 32 bytes of plaintext
        if (length < minimum || length > maximum) {
            throw new TamperedFileException("Invalid chunk length (file is damaged)");
        }
        return readExactly(in, length, "chunk");
    }

    private static int readInt(DataInputStream in, String what) throws IOException, TamperedFileException {
        try {
            return in.readInt();
        } catch (EOFException e) {
            throw new TamperedFileException("File is truncated (" + what + " incomplete)", e);
        }
    }

    private static byte[] readExactly(DataInputStream in, int length, String what)
            throws IOException, TamperedFileException {
        byte[] bytes = new byte[length];
        try {
            in.readFully(bytes);
        } catch (EOFException e) {
            throw new TamperedFileException("File is truncated (" + what + " incomplete)", e);
        }
        return bytes;
    }
}
