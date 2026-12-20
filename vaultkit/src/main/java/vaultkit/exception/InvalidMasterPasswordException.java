package vaultkit.exception;

/**
 * Thrown when a key cannot be unwrapped or a vault cannot be decrypted.
 * AES-GCM cannot tell "wrong password" from "header was modified", so the message says both.
 */
public class InvalidMasterPasswordException extends VaultkitException {
    private static final long serialVersionUID = 1L;

    public InvalidMasterPasswordException(String message) {
        super(message);
    }
}
