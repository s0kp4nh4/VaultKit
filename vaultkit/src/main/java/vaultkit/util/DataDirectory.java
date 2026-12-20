package vaultkit.util;

import java.io.IOException;
import java.nio.file.Files;
import java.nio.file.Path;

/** Finds the folder that holds Vaultkit's data (default: ~/.vaultkit). */
public final class DataDirectory {
    public static final String VAULT_FILE_NAME = "vault.vkv";

    private final Path root;

    public DataDirectory(Path root) {
        if (root == null) {
            throw new IllegalArgumentException("A data folder is required");
        }
        this.root = root.toAbsolutePath().normalize();
    }

    public static DataDirectory defaultLocation() {
        return new DataDirectory(Path.of(System.getProperty("user.home"), ".vaultkit"));
    }

    public Path root() {
        return root;
    }

    public Path vaultFile() {
        return root.resolve(VAULT_FILE_NAME);
    }

    /** Creates the folder if needed and returns it. */
    public Path ensureExists() throws IOException {
        Files.createDirectories(root);
        return root;
    }
}
