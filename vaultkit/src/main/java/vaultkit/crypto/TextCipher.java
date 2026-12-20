package vaultkit.crypto;

import vaultkit.exception.InvalidMasterPasswordException;
import vaultkit.exception.TamperedFileException;

import javax.crypto.SecretKey;
import java.nio.charset.StandardCharsets;
import java.util.Arrays;
import java.util.Base64;

/** Password-based text encryption. Output is Base64 of {@code salt (16) || IV (12) || ciphertext || tag (16)}. */
public final class TextCipher {
    private TextCipher() {
    }

    public static String encrypt(String text, char[] password) {
        byte[] salt = KeyDeriver.newSalt();
        SecretKey key = KeyDeriver.derive(password, salt);
        byte[] plain = text.getBytes(StandardCharsets.UTF_8);
        byte[] sealed = AesGcmService.encrypt(key, plain, salt);
        Arrays.fill(plain, (byte) 0);

        byte[] out = new byte[salt.length + sealed.length];
        System.arraycopy(salt, 0, out, 0, salt.length);
        System.arraycopy(sealed, 0, out, salt.length, sealed.length);
        return Base64.getEncoder().encodeToString(out);
    }

    public static String decrypt(String base64, char[] password)
            throws TamperedFileException, InvalidMasterPasswordException {
        byte[] data;
        try {
            data = Base64.getDecoder().decode(base64.trim());
        } catch (IllegalArgumentException e) {
            throw new TamperedFileException("The text is not valid Base64", e);
        }
        if (data.length < KeyDeriver.SALT_LENGTH + AesGcmService.IV_LENGTH + AesGcmService.TAG_LENGTH) {
            throw new TamperedFileException("The encrypted text is too short");
        }
        byte[] salt = Arrays.copyOfRange(data, 0, KeyDeriver.SALT_LENGTH);
        byte[] sealed = Arrays.copyOfRange(data, KeyDeriver.SALT_LENGTH, data.length);
        SecretKey key = KeyDeriver.derive(password, salt);
        try {
            byte[] plain = AesGcmService.decrypt(key, sealed, salt);
            String text = new String(plain, StandardCharsets.UTF_8);
            Arrays.fill(plain, (byte) 0);
            return text;
        } catch (TamperedFileException e) {
            throw new InvalidMasterPasswordException("Wrong password, or the text was modified");
        }
    }
}
