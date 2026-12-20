package vaultkit.domain;

import java.time.Instant;
import java.util.List;

/** Factory pattern: builds the right entry type from a saved record. */
public final class VaultItemFactory {
    private VaultItemFactory() {
    }

    /** @throws IllegalArgumentException if the record is malformed or has an unknown type */
    public static VaultItem fromRecord(List<String> r) {
        if (r.size() < 3) {
            throw new IllegalArgumentException("Record is too short");
        }
        String type = r.get(0);
        String title = r.get(1);
        Instant createdAt = Instant.parse(r.get(2));
        return switch (type) {
            case LoginEntry.TYPE -> {
                expectSize(r, 6);
                yield new LoginEntry(title, createdAt, r.get(3), r.get(4).toCharArray(), r.get(5));
            }
            case SecureNote.TYPE -> {
                expectSize(r, 4);
                yield new SecureNote(title, createdAt, r.get(3));
            }
            case CardEntry.TYPE -> {
                expectSize(r, 7);
                yield new CardEntry(title, createdAt, r.get(3), r.get(4), r.get(5), r.get(6));
            }
            default -> throw new IllegalArgumentException("Unknown item type: " + type);
        };
    }

    private static void expectSize(List<String> record, int size) {
        if (record.size() != size) {
            throw new IllegalArgumentException("Wrong number of fields for " + record.get(0));
        }
    }
}
