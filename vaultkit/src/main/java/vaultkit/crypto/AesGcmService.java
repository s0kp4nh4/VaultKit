package vaultkit.crypto;

import vaultkit.exception.TamperedFileException;

import javax.crypto.Cipher;
import javax.crypto.KeyGenerator;
import javax.crypto.SecretKey;
import javax.crypto.AEADBadTagException;
import javax.crypto.spec.GCMParameterSpec;
import java.security.GeneralSecurityException;
import java.security.NoSuchAlgorithmException;
import java.security.SecureRandom;

/**
 * AES-256-GCM helper. Every call to {@link #encrypt} uses a fresh random 96-bit IV,
 * and the output layout is {@code IV (12) || ciphertext || tag (16)}.
 * The optional AAD (additional authenticated data) is authenticated but not encrypted.
 */
public final class AesGcmService {
    public static final int IV_LENGTH = 12;
    public static final int TAG_LENGTH = 16;
    private static final String TRANSFORMATION = "AES/GCM/NoPadding";
    private static final SecureRandom RNG = new SecureRandom();

    private AesGcmService() {
    }

    public static SecretKey newKey() {
        try {
            KeyGenerator generator = KeyGenerator.getInstance("AES");
            generator.init(256, RNG);
            return generator.generateKey();
        } catch (NoSuchAlgorithmException e) {
            throw new IllegalStateException("AES is not available", e);
        }
    }

    public static byte[] randomBytes(int length) {
        byte[] bytes = new byte[length];
        RNG.nextBytes(bytes);
        return bytes;
    }

    public static byte[] encrypt(SecretKey key, byte[] plain, byte[] aad) {
        try {
            byte[] iv = randomBytes(IV_LENGTH);
            Cipher cipher = Cipher.getInstance(TRANSFORMATION);
            cipher.init(Cipher.ENCRYPT_MODE, key, new GCMParameterSpec(TAG_LENGTH * 8, iv));
            if (aad != null) {
                cipher.updateAAD(aad);
            }
            byte[] out = new byte[IV_LENGTH + cipher.getOutputSize(plain.length)];
            System.arraycopy(iv, 0, out, 0, IV_LENGTH);
            cipher.doFinal(plain, 0, plain.length, out, IV_LENGTH);
            return out;
        } catch (GeneralSecurityException e) {
            throw new IllegalStateException("Encryption failed", e);
        }
    }

    public static byte[] decrypt(SecretKey key, byte[] data, byte[] aad) throws TamperedFileException {
        if (data.length < IV_LENGTH + TAG_LENGTH) {
            throw new TamperedFileException("Encrypted block is too short");
        }
        try {
            Cipher cipher = Cipher.getInstance(TRANSFORMATION);
            cipher.init(Cipher.DECRYPT_MODE, key, new GCMParameterSpec(TAG_LENGTH * 8, data, 0, IV_LENGTH));
            if (aad != null) {
                cipher.updateAAD(aad);
            }
            return cipher.doFinal(data, IV_LENGTH, data.length - IV_LENGTH);
        } catch (AEADBadTagException e) {
            throw new TamperedFileException("Authentication failed: wrong key or the data was modified", e);
        } catch (GeneralSecurityException e) {
            throw new IllegalStateException("Decryption failed", e);
        }
    }
}
