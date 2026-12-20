package vaultkit.exception;

/** Base class for all checked Vaultkit errors. */
public class VaultkitException extends Exception {
    public VaultkitException(String message) {
        super(message);
    }

    public VaultkitException(String message, Throwable cause) {
        super(message, cause);
    }
}
