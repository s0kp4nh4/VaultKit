package vaultkit.file;

import vaultkit.crypto.AesGcmService;
import vaultkit.crypto.ChunkCipher;
import vaultkit.crypto.HashService;
import vaultkit.crypto.KeyDeriver;

import javax.crypto.SecretKey;
import java.io.BufferedInputStream;
import java.io.BufferedOutputStream;
import java.io.ByteArrayOutputStream;
import java.io.DataOutputStream;
import java.io.IOException;
import java.io.InputStream;
import java.io.OutputStream;
import java.nio.file.Files;
import java.nio.file.NoSuchFileException;
import java.nio.file.Path;
import java.nio.file.StandardCopyOption;
import java.security.MessageDigest;
import java.util.Arrays;

/**
 * Streams a file (or a folder, zipped first) through AES-256-GCM in fixed-size chunks,
 * so memory use stays constant (about two chunks) however large the input is.
 *
 * <pre>
 * File layout
 *   header   : "VKLK" | version(1) | kind(1: 0 file, 1 folder) | salt(16) | chunkSize(4) | fileId(16)   = 42 bytes
 *   key      : length(4) | AES-GCM( passwordKey, randomFileKey, AAD = header )
 *   chunks   : [ type(1) | length(4) | IV(12) + ciphertext + tag(16) ] ...   type 0 = data, 1 = last data chunk
 *   footer   : [ type 2   | length(4) | sealed SHA-256 of the whole plaintext ]
 * </pre>
 *
 * Envelope encryption: a random key per file does the bulk work, and only that small key is wrapped by the
 * password-derived key.
 */
public final class FileEncryptor {
    static final byte[] MAGIC = {'V', 'K', 'L', 'K'};
    static final byte VERSION = 1;
    static final int FILE_ID_LENGTH = 16;
    /** magic + version + kind + salt + chunkSize + fileId */
    static final int HEADER_SIZE = 4 + 1 + 1 + KeyDeriver.SALT_LENGTH + 4 + FILE_ID_LENGTH;
    static final int MAX_CHUNK_SIZE = 64 * 1024 * 1024;
    public static final int DEFAULT_CHUNK_SIZE = 1024 * 1024;

    private final int chunkSize;
    private final ProgressListener progress;

    public FileEncryptor() {
        this(DEFAULT_CHUNK_SIZE, ProgressListener.NONE);
    }

    public FileEncryptor(ProgressListener progress) {
        this(DEFAULT_CHUNK_SIZE, progress);
    }

    public FileEncryptor(int chunkSize, ProgressListener progress) {
        if (chunkSize < 1 || chunkSize > MAX_CHUNK_SIZE) {
            throw new IllegalArgumentException("chunkSize must be between 1 and " + MAX_CHUNK_SIZE);
        }
        this.chunkSize = chunkSize;
        this.progress = progress == null ? ProgressListener.NONE : progress;
    }

    /** @return the SHA-256 (hex) of the original data, also stored (encrypted) inside the output file */
    public String encrypt(Path input, Path output, char[] password) throws IOException {
        if (!Files.exists(input)) {
            throw new NoSuchFileException(input.toString());
        }
        if (Files.exists(output) && Files.isSameFile(input, output)) {
            throw new IOException("Input and output must be different");
        }
        boolean folder = Files.isDirectory(input);
        Path source = input;
        Path tempZip = null;
        try {
            if (folder) {
                tempZip = Files.createTempFile("vaultkit-", ".zip");
                FolderZipper.zip(input, tempZip);
                source = tempZip;
            }
            return encryptStream(source, output, password, folder);
        } finally {
            if (tempZip != null) {
                Files.deleteIfExists(tempZip);
            }
        }
    }

    private String encryptStream(Path source, Path output, char[] password, boolean folder) throws IOException {
        byte[] salt = KeyDeriver.newSalt();
        byte[] fileId = AesGcmService.randomBytes(FILE_ID_LENGTH);
        SecretKey passwordKey = KeyDeriver.derive(password, salt);
        SecretKey fileKey = AesGcmService.newKey();

        ByteArrayOutputStream headerBuffer = new ByteArrayOutputStream(HEADER_SIZE);
        DataOutputStream headerOut = new DataOutputStream(headerBuffer);
        headerOut.write(MAGIC);
        headerOut.writeByte(VERSION);
        headerOut.writeByte(folder ? 1 : 0);
        headerOut.write(salt);
        headerOut.writeInt(chunkSize);
        headerOut.write(fileId);
        byte[] header = headerBuffer.toByteArray();

        byte[] rawKey = fileKey.getEncoded();
        byte[] wrappedKey = AesGcmService.encrypt(passwordKey, rawKey, header);
        Arrays.fill(rawKey, (byte) 0);

        Path part = output.resolveSibling(output.getFileName() + ".part");
        long total = Files.size(source);
        MessageDigest digest = HashService.sha256();
        boolean success = false;
        String hex;
        try {
            try (InputStream in = new BufferedInputStream(Files.newInputStream(source));
                 DataOutputStream out = new DataOutputStream(new BufferedOutputStream(Files.newOutputStream(part)))) {
                out.write(header);
                out.writeInt(wrappedKey.length);
                out.write(wrappedKey);

                ChunkCipher cipher = new ChunkCipher(fileKey, fileId);
                long index = 0;
                long done = 0;
                byte[] current = in.readNBytes(chunkSize);
                while (true) {
                    byte[] next = in.readNBytes(chunkSize);   // read ahead to know whether this is the last chunk
                    boolean last = next.length == 0;
                    byte type = last ? ChunkCipher.LAST : ChunkCipher.DATA;
                    digest.update(current);
                    writeRecord(out, type, cipher.seal(index, type, current));
                    done += current.length;
                    progress.onProgress(done, total);
                    Arrays.fill(current, (byte) 0);
                    if (last) {
                        break;
                    }
                    current = next;
                    index++;
                }
                byte[] plainDigest = digest.digest();
                writeRecord(out, ChunkCipher.FOOTER, cipher.seal(index + 1, ChunkCipher.FOOTER, plainDigest));
                progress.onProgress(total, total);
                hex = HashService.toHex(plainDigest);
            }
            // streams are closed here, so the file is complete; only now does it replace the output
            Files.move(part, output, StandardCopyOption.REPLACE_EXISTING);
            success = true;
            return hex;
        } finally {
            if (!success) {
                Files.deleteIfExists(part);   // never leave a half-written file behind
            }
        }
    }

    private static void writeRecord(DataOutputStream out, byte type, byte[] sealed) throws IOException {
        out.writeByte(type);
        out.writeInt(sealed.length);
        out.write(sealed);
    }
}
