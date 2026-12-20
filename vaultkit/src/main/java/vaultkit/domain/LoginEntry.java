package vaultkit.domain;

import java.time.Instant;
import java.util.Arrays;
import java.util.List;

/** A website or app login. The password is kept in a char[] so it can be wiped. */
public final class LoginEntry extends VaultItem {
    public static final String TYPE = "LOGIN";

    private String username;
    private char[] password;
    private String url;

    public LoginEntry(String title, String username, char[] password, String url) {
        this(title, Instant.now(), username, password, url);
    }

    LoginEntry(String title, Instant createdAt, String username, char[] password, String url) {
        super(title, createdAt);
        this.username = username;
        this.password = password.clone();
        this.url = url == null ? "" : url;
    }

    public String getUsername() {
        return username;
    }

    public void setUsername(String username) {
        this.username = username;
    }

    /** Returns a copy; the caller should wipe it after use. */
    public char[] getPassword() {
        return password.clone();
    }

    public void setPassword(char[] newPassword) {
        Arrays.fill(password, '\0');
        password = newPassword.clone();
    }

    public String getUrl() {
        return url;
    }

    public void setUrl(String url) {
        this.url = url == null ? "" : url;
    }

    @Override
    public String getType() {
        return TYPE;
    }

    @Override
    public void validate() {
        super.validate();
        require(!isBlank(username), "Username is required");
        require(password.length > 0, "Password is required");
    }

    @Override
    public String display() {
        return "[Login] " + getTitle() + " | user: " + username + " | password: ********";
    }

    @Override
    public String details() {
        return "[Login] " + getTitle() + "\n  user:     " + username
                + "\n  password: " + new String(password)
                + "\n  url:      " + url;
    }

    @Override
    protected List<String> extraFields() {
        // The String copy of the password is short-lived, but Java cannot wipe Strings.
        return List.of(username, new String(password), url);
    }

    @Override
    public void wipe() {
        Arrays.fill(password, '\0');
    }
}
