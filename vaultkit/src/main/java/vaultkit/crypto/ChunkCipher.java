package vaultkit.crypto;

import vaultkit.exception.TamperedFileException;

import javax.crypto.SecretKey;
import java.nio.ByteBuffer;

/**
 * Encrypts one chunk of a file with AES-256-GCM.
 * The authenticated data (AAD) is {@code fileId || chunkIndex || recordType}, so:
 * <ul>
 *   <li>moving or swapping chunks changes the index, and authentication fails;</li>
 *   <li>cutting the file short removes the chunk marked LAST, which is detected;</li>
 *   <li>chunks copied from another file carry a different fileId, and authentication fails.</li>
 * </ul>
 */
public final class ChunkCipher {
    public static final byte DATA = 0;
    public static final byte LAST = 1;
    public static final byte FOOTER = 2;

    private final SecretKey fileKey;
    private final byte[] fileId;

    public ChunkCipher(SecretKey fileKey, byte[] fileId) {
        this.fileKey = fileKey;
        this.fileId = fileId.clone();
    }

    public byte[] seal(long index, byte type, byte[] plain) {
        return AesGcmService.encrypt(fileKey, plain, aad(index, type));
    }

    public byte[] open(long index, byte type, byte[] sealed) throws TamperedFileException {
        try {
            return AesGcmService.decrypt(fileKey, sealed, aad(index, type));
        } catch (TamperedFileException e) {
            throw new TamperedFileException(
                    "Chunk " + index + " failed authentication (modified, reordered, or from another file)", e);
        }
    }

    private byte[] aad(long index, byte type) {
        return ByteBuffer.allocate(fileId.length + Long.BYTES + 1)
                .put(fileId).putLong(index).put(type).array();
    }
}
