package vaultkit.domain;

import java.time.Instant;
import java.util.ArrayList;
import java.util.List;

/**
 * Abstraction + inheritance: shared fields and validation for every vault entry.
 * The vault calls {@link #validate()} and {@link #display()} without knowing the concrete type (polymorphism).
 */
public abstract class VaultItem {
    private String title;
    private final Instant createdAt;

    protected VaultItem(String title, Instant createdAt) {
        this.title = title;
        this.createdAt = createdAt;
    }

    public String getTitle() {
        return title;
    }

    public void setTitle(String title) {
        this.title = title;
    }

    public Instant getCreatedAt() {
        return createdAt;
    }

    /** Short type tag used when saving, for example "LOGIN". */
    public abstract String getType();

    /** One masked line, safe to print in a list. */
    public abstract String display();

    /** Full text including secrets, shown only when the user asks to reveal an item. */
    public abstract String details();

    /** The type-specific fields, in the order the factory reads them back. */
    protected abstract List<String> extraFields();

    /** Subclasses call {@code super.validate()} and then add their own rules. */
    public void validate() {
        require(!isBlank(title), "Title is required");
    }

    /** Overwrites sensitive data held in memory. */
    public void wipe() {
    }

    /** Flat record: type, title, createdAt, then the type-specific fields. */
    public final List<String> toRecord() {
        List<String> record = new ArrayList<>();
        record.add(getType());
        record.add(title);
        record.add(createdAt.toString());
        record.addAll(extraFields());
        return record;
    }

    protected static void require(boolean condition, String message) {
        if (!condition) {
            throw new IllegalArgumentException(message);
        }
    }

    protected static boolean isBlank(String value) {
        return value == null || value.isBlank();
    }
}
