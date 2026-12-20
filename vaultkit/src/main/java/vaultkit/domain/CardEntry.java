package vaultkit.domain;

import java.time.Instant;
import java.util.List;

/** A payment card. For this course project, enter test data only. */
public final class CardEntry extends VaultItem {
    public static final String TYPE = "CARD";

    private String holder;
    private String number;
    private String expiry;
    private String cvv;

    public CardEntry(String title, String holder, String number, String expiry, String cvv) {
        this(title, Instant.now(), holder, number, expiry, cvv);
    }

    CardEntry(String title, Instant createdAt, String holder, String number, String expiry, String cvv) {
        super(title, createdAt);
        this.holder = holder;
        this.number = number;
        this.expiry = expiry;
        this.cvv = cvv;
    }

    @Override
    public String getType() {
        return TYPE;
    }

    @Override
    public void validate() {
        super.validate();
        require(!isBlank(holder), "Card holder is required");
        require(number != null && number.matches("\\d{12,19}"), "Card number must be 12-19 digits");
        require(expiry != null && expiry.matches("(0[1-9]|1[0-2])/\\d{2}"), "Expiry must look like MM/YY");
        require(cvv != null && cvv.matches("\\d{3,4}"), "CVV must be 3 or 4 digits");
    }

    @Override
    public String display() {
        String last4 = number.length() >= 4 ? number.substring(number.length() - 4) : number;
        return "[Card]  " + getTitle() + " | **** **** **** " + last4 + " | exp " + expiry;
    }

    @Override
    public String details() {
        return "[Card] " + getTitle() + "\n  holder: " + holder + "\n  number: " + number
                + "\n  expiry: " + expiry + "\n  cvv:    " + cvv;
    }

    @Override
    protected List<String> extraFields() {
        return List.of(holder, number, expiry, cvv);
    }
}
