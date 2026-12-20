package vaultkit.exception;

/** Thrown when authentication fails, or a file is truncated, reordered, extended or not a Vaultkit file. */
public class TamperedFileException extends VaultkitException {
    public TamperedFileException(String message) {
        super(message);
    }

    public TamperedFileException(String message, Throwable cause) {
        super(message, cause);
    }
}
