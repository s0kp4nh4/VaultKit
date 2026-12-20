package vaultkit.ui;

import vaultkit.crypto.HashService;
import vaultkit.crypto.TextCipher;
import vaultkit.domain.CardEntry;
import vaultkit.domain.LoginEntry;
import vaultkit.domain.SecureNote;
import vaultkit.domain.VaultItem;
import vaultkit.exception.InvalidMasterPasswordException;
import vaultkit.exception.VaultkitException;
import vaultkit.file.DecryptResult;
import vaultkit.file.FileDecryptor;
import vaultkit.file.FileEncryptor;
import vaultkit.generator.PasswordGenerator;
import vaultkit.generator.PassphraseStrategy;
import vaultkit.generator.RandomPasswordStrategy;
import vaultkit.service.VaultService;
import vaultkit.storage.EncryptedFileVaultRepository;
import vaultkit.util.DataDirectory;

import java.io.IOException;
import java.nio.file.Files;
import java.nio.file.Path;
import java.util.Arrays;
import java.util.List;

/** Terminal menu: password vault, file locker, text encryption and password generator. */
public final class Main {
    private static final int MIN_PASSWORD_LENGTH = 12;

    private final Terminal t = new Terminal();
    private final DataDirectory data;

    private Main(DataDirectory data) {
        this.data = data;
    }

    /** Optional argument: the folder where the vault is stored (default: ~/.vaultkit). */
    public static void main(String[] args) {
        DataDirectory data = args.length > 0 ? new DataDirectory(Path.of(args[0])) : DataDirectory.defaultLocation();
        try {
            new Main(data).run();
        } catch (Terminal.EndOfInput e) {
            System.out.println();
        }
    }

    private interface Action {
        void run() throws Exception;
    }

    private void run() {
        t.println("=== Vaultkit: password vault & file locker ===");
        while (true) {
            t.println("\n1) Password vault\n2) File locker\n3) Text encrypt / decrypt\n4) Generate a password\n0) Exit");
            switch (t.ask("> ")) {
                case "1" -> guarded(this::vaultMenu);
                case "2" -> guarded(this::lockerMenu);
                case "3" -> guarded(this::textMenu);
                case "4" -> guarded(this::generatorMenu);
                case "0" -> {
                    return;
                }
                default -> t.println("Please choose 0-4.");
            }
        }
    }

    private void guarded(Action action) {
        try {
            action.run();
        } catch (Terminal.EndOfInput e) {
            throw e;
        } catch (VaultkitException e) {
            t.println("ERROR: " + e.getMessage());
        } catch (IllegalArgumentException e) {
            t.println("ERROR: " + e.getMessage());
        } catch (IOException e) {
            t.println("I/O error: " + e.getMessage());
        } catch (Exception e) {
            t.println("Unexpected error: " + e);
        }
    }

    // ------------------------------------------------------------------ vault

    private void vaultMenu() throws Exception {
        VaultService service = new VaultService(new EncryptedFileVaultRepository(data.vaultFile()));
        try {
            if (!service.exists()) {
                t.println("No vault found. Creating one in " + data.root());
                char[] master = askNewPassword("Choose a master password");
                if (master == null) {
                    return;
                }
                try {
                    service.create(master);
                } finally {
                    Arrays.fill(master, '\0');
                }
                t.println("Vault created.");
            } else {
                for (int attempt = 1; attempt <= 3 && !service.isOpen(); attempt++) {
                    char[] password = t.askPassword("Master password: ");
                    try {
                        service.unlock(password);
                    } catch (InvalidMasterPasswordException e) {
                        t.println(e.getMessage());
                    } finally {
                        Arrays.fill(password, '\0');
                    }
                }
                if (!service.isOpen()) {
                    t.println("Too many failed attempts.");
                    return;
                }
            }
            vaultLoop(service);
        } finally {
            service.close();
        }
    }

    private void vaultLoop(VaultService service) throws Exception {
        while (true) {
            t.println("\n-- Vault: " + service.size() + " item(s) --");
            t.println("1) List   2) Add login   3) Add note   4) Add card (test data only)\n"
                    + "5) Search 6) Reveal item 7) Delete item 8) Change master password   0) Lock");
            switch (t.ask("vault> ")) {
                case "1" -> printItems(service.items());
                case "2" -> {
                    String title = t.ask("Title: ");
                    String user = t.ask("Username: ");
                    char[] password = t.askPassword("Password: ");
                    try {
                        String url = t.ask("URL (optional): ");
                        addAndSave(service, new LoginEntry(title, user, password, url));
                    } finally {
                        Arrays.fill(password, '\0');
                    }
                }
                case "3" -> addAndSave(service, new SecureNote(t.ask("Title: "), t.ask("Note: ")));
                case "4" -> addAndSave(service, new CardEntry(t.ask("Title: "), t.ask("Card holder: "),
                        t.ask("Card number: "), t.ask("Expiry (MM/YY): "), t.ask("CVV: ")));
                case "5" -> printItems(service.search(t.ask("Search title: ")));
                case "6" -> {
                    int index = pick(service.items(), "Item number to reveal: ");
                    if (index >= 0) {
                        t.println(service.items().get(index).details());
                    }
                }
                case "7" -> {
                    List<VaultItem> items = service.items();
                    int index = pick(items, "Item number to delete: ");
                    if (index >= 0 && t.ask("Delete '" + items.get(index).getTitle() + "'? (y/N) ")
                            .equalsIgnoreCase("y")) {
                        service.remove(index);
                        t.println("Deleted.");
                    }
                }
                case "8" -> {
                    char[] fresh = askNewPassword("Choose a new master password");
                    if (fresh != null) {
                        try {
                            service.changeMasterPassword(fresh);
                            t.println("Master password changed.");
                        } finally {
                            Arrays.fill(fresh, '\0');
                        }
                    }
                }
                case "0" -> {
                    t.println("Vault locked.");
                    return;
                }
                default -> t.println("Please choose 0-8.");
            }
        }
    }

    private void addAndSave(VaultService service, VaultItem item) throws IOException {
        try {
            service.add(item);
        } catch (IllegalArgumentException e) {
            item.wipe();
            t.println("Not saved: " + e.getMessage());
            return;
        } catch (IOException e) {
            item.wipe();
            throw e;
        }
        t.println("Saved.");
    }

    private void printItems(List<VaultItem> items) {
        if (items.isEmpty()) {
            t.println("(nothing to show)");
            return;
        }
        for (int i = 0; i < items.size(); i++) {
            t.println((i + 1) + ") " + items.get(i).display());
        }
    }

    /** @return a zero-based index into the given list, or -1 if the input was not valid */
    private int pick(List<VaultItem> items, String prompt) {
        printItems(items);
        if (items.isEmpty()) {
            return -1;
        }
        try {
            int number = Integer.parseInt(t.ask(prompt));
            if (number >= 1 && number <= items.size()) {
                return number - 1;
            }
        } catch (NumberFormatException ignored) {
            // falls through to the message below
        }
        t.println("Not a valid item number.");
        return -1;
    }

    // ------------------------------------------------------------ file locker

    private void lockerMenu() throws Exception {
        t.println("\n1) Encrypt a file or folder\n2) Decrypt a .vkenc file\n3) Show SHA-256 of a file\n0) Back");
        switch (t.ask("locker> ")) {
            case "1" -> {
                Path in = path(t.ask("File or folder to encrypt: "));
                String answer = t.ask("Output file [" + in + ".vkenc]: ");
                Path out = answer.isEmpty() ? Path.of(in + ".vkenc") : path(answer);
                if (!confirmOverwrite(out)) {
                    return;
                }
                char[] password = askNewPassword("Password for this file");
                if (password == null) {
                    return;
                }
                try {
                    String sha = new FileEncryptor(new ConsoleProgressBar("Encrypting")).encrypt(in, out, password);
                    t.println("Done -> " + out + "\nSHA-256 of the original: " + sha);
                } finally {
                    Arrays.fill(password, '\0');
                }
            }
            case "2" -> {
                Path in = path(t.ask("Encrypted file: "));
                String name = in.getFileName() == null ? "" : in.getFileName().toString();
                String base = name.endsWith(".vkenc")
                        ? name.substring(0, name.length() - ".vkenc".length())
                        : name + ".decrypted";
                Path fallback = in.resolveSibling(base.isEmpty() ? "decrypted" : base);
                String answer = t.ask("Restore to [" + fallback + "]: ");
                Path out = answer.isEmpty() ? fallback : path(answer);
                if (!confirmOverwrite(out)) {
                    return;
                }
                char[] password = t.askPassword("Password: ");
                try {
                    DecryptResult result = new FileDecryptor(new ConsoleProgressBar("Decrypting"))
                            .decrypt(in, out, password);
                    t.println("Done -> " + result.output() + (result.wasFolder() ? " (folder restored)" : "")
                            + "\nIntegrity check passed. SHA-256 of the restored data: " + result.sha256());
                } finally {
                    Arrays.fill(password, '\0');
                }
            }
            case "3" -> t.println(HashService.sha256Hex(path(t.ask("File: "))));
            case "0" -> {
            }
            default -> t.println("Please choose 0-3.");
        }
    }

    // ------------------------------------------------------------------- text

    private void textMenu() throws Exception {
        t.println("\n1) Encrypt text\n2) Decrypt text\n0) Back");
        switch (t.ask("text> ")) {
            case "1" -> {
                String text = t.ask("Text to encrypt: ");
                char[] password = askNewPassword("Password");
                if (password == null) {
                    return;
                }
                try {
                    t.println("Encrypted (Base64):\n" + TextCipher.encrypt(text, password));
                } finally {
                    Arrays.fill(password, '\0');
                }
            }
            case "2" -> {
                String encrypted = t.ask("Encrypted text (Base64): ");
                char[] password = t.askPassword("Password: ");
                try {
                    t.println("Decrypted:\n" + TextCipher.decrypt(encrypted, password));
                } finally {
                    Arrays.fill(password, '\0');
                }
            }
            case "0" -> {
            }
            default -> t.println("Please choose 0-2.");
        }
    }

    // -------------------------------------------------------------- generator

    private void generatorMenu() {
        t.println("\n1) Random password (20 characters, all types)\n2) Passphrase (5 words)\n0) Back");
        switch (t.ask("generate> ")) {
            case "1" -> t.println("Password: " + new PasswordGenerator(new RandomPasswordStrategy()).generate());
            case "2" -> t.println("Passphrase: " + new PasswordGenerator(new PassphraseStrategy()).generate());
            case "0" -> {
            }
            default -> t.println("Please choose 0-2.");
        }
    }

    // ---------------------------------------------------------------- helpers

    /** Asks twice and enforces the password rules. Returns null if the user cancels with an empty line. */
    private char[] askNewPassword(String label) {
        t.println(label + ": at least " + MIN_PASSWORD_LENGTH
                + " characters, using 3 of: lowercase, uppercase, digits, symbols. Empty to cancel.");
        while (true) {
            char[] first = t.askPassword("Password: ");
            if (first.length == 0) {
                return null;
            }
            if (!strongEnough(first)) {
                t.println("Too weak. Try a longer password that mixes character types.");
                Arrays.fill(first, '\0');
                continue;
            }
            char[] second = t.askPassword("Repeat password: ");
            boolean same = Arrays.equals(first, second);
            Arrays.fill(second, '\0');
            if (same) {
                return first;
            }
            t.println("The passwords do not match.");
            Arrays.fill(first, '\0');
        }
    }

    private static boolean strongEnough(char[] password) {
        if (password.length < MIN_PASSWORD_LENGTH) {
            return false;
        }
        boolean lower = false;
        boolean upper = false;
        boolean digit = false;
        boolean symbol = false;
        for (char c : password) {
            if (Character.isLowerCase(c)) {
                lower = true;
            } else if (Character.isUpperCase(c)) {
                upper = true;
            } else if (Character.isDigit(c)) {
                digit = true;
            } else {
                symbol = true;
            }
        }
        return (lower ? 1 : 0) + (upper ? 1 : 0) + (digit ? 1 : 0) + (symbol ? 1 : 0) >= 3;
    }

    private boolean confirmOverwrite(Path target) {
        return !Files.exists(target) || t.ask(target + " already exists. Overwrite? (y/N) ").equalsIgnoreCase("y");
    }

    /** Accepts paths pasted with surrounding quotes. */
    private static Path path(String text) {
        String cleaned = text.trim();
        if (cleaned.length() >= 2 && cleaned.startsWith("\"") && cleaned.endsWith("\"")) {
            cleaned = cleaned.substring(1, cleaned.length() - 1);
        }
        if (cleaned.isEmpty()) {
            throw new IllegalArgumentException("No path given");
        }
        return Path.of(cleaned);
    }
}
