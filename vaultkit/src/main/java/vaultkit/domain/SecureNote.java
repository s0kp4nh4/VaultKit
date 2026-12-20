package vaultkit.domain;

import java.time.Instant;
import java.util.List;

/** Free text that should be stored encrypted. */
public final class SecureNote extends VaultItem {
    public static final String TYPE = "NOTE";

    private String body;

    public SecureNote(String title, String body) {
        this(title, Instant.now(), body);
    }

    SecureNote(String title, Instant createdAt, String body) {
        super(title, createdAt);
        this.body = body == null ? "" : body;
    }

    public String getBody() {
        return body;
    }

    public void setBody(String body) {
        this.body = body == null ? "" : body;
    }

    @Override
    public String getType() {
        return TYPE;
    }

    @Override
    public void validate() {
        super.validate();
        require(!isBlank(body), "The note is empty");
    }

    @Override
    public String display() {
        return "[Note]  " + getTitle() + " | " + body.length() + " characters";
    }

    @Override
    public String details() {
        return "[Note] " + getTitle() + "\n" + body;
    }

    @Override
    protected List<String> extraFields() {
        return List.of(body);
    }
}
