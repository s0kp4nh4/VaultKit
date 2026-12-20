package vaultkit.exception;

/** Thrown when a vault file is not a valid Vaultkit vault, or its decrypted contents cannot be parsed. */
public class CorruptedVaultException extends VaultkitException {
    private static final long serialVersionUID = 1L;

    public CorruptedVaultException(String message) {
        super(message);
    }

    public CorruptedVaultException(String message, Throwable cause) {
        super(message, cause);
    }
}
