package vaultkit.exception;

/** Base class for all checked Vaultkit errors. */
public class VaultkitException extends Exception {
    private static final long serialVersionUID = 1L;

    public VaultkitException(String message) {
        super(message);
    }

    public VaultkitException(String message, Throwable cause) {
        super(message, cause);
    }
}
