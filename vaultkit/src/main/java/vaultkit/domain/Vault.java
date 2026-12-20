package vaultkit.domain;

import java.nio.charset.StandardCharsets;
import java.util.ArrayList;
import java.util.Base64;
import java.util.Collections;
import java.util.List;
import java.util.Locale;

/** Composition: a vault contains {@link VaultItem}s and only ever talks to them through the base class. */
public final class Vault {
    private final List<VaultItem> items = new ArrayList<>();

    /** @throws IllegalArgumentException if the item fails its own validation */
    public void add(VaultItem item) {
        item.validate();
        items.add(item);
    }

    public VaultItem remove(int index) {
        return items.remove(index);
    }

    public List<VaultItem> items() {
        return Collections.unmodifiableList(items);
    }

    public int size() {
        return items.size();
    }

    public List<VaultItem> search(String query) {
        String q = query.toLowerCase(Locale.ROOT);
        return items.stream()
                .filter(item -> item.getTitle().toLowerCase(Locale.ROOT).contains(q))
                .toList();
    }

    public void wipe() {
        items.forEach(VaultItem::wipe);
        items.clear();
    }

    /**
     * One line per item, each field Base64-encoded and joined with ':' (Base64 never contains ':' or newlines).
     * The caller encrypts these bytes and should wipe them afterwards.
     */
    public byte[] serialize() {
        StringBuilder text = new StringBuilder();
        for (VaultItem item : items) {
            List<String> fields = item.toRecord();
            for (int i = 0; i < fields.size(); i++) {
                if (i > 0) {
                    text.append(':');
                }
                text.append(Base64.getEncoder().encodeToString(fields.get(i).getBytes(StandardCharsets.UTF_8)));
            }
            text.append('\n');
        }
        return text.toString().getBytes(StandardCharsets.UTF_8);
    }

    /** @throws IllegalArgumentException if the data is malformed */
    public static Vault deserialize(byte[] data) {
        Vault vault = new Vault();
        String text = new String(data, StandardCharsets.UTF_8);
        for (String line : text.split("\n")) {
            if (line.isEmpty()) {
                continue;
            }
            List<String> fields = new ArrayList<>();
            for (String encoded : line.split(":", -1)) {
                fields.add(new String(Base64.getDecoder().decode(encoded), StandardCharsets.UTF_8));
            }
            vault.items.add(VaultItemFactory.fromRecord(fields));
        }
        return vault;
    }
}
