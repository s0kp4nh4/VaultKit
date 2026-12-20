package vaultkit;

import vaultkit.crypto.HashService;
import vaultkit.crypto.TextCipher;
import vaultkit.domain.CardEntry;
import vaultkit.domain.LoginEntry;
import vaultkit.domain.SecureNote;
import vaultkit.domain.Vault;
import vaultkit.exception.CorruptedVaultException;
import vaultkit.exception.InvalidMasterPasswordException;
import vaultkit.exception.TamperedFileException;
import vaultkit.exception.VaultkitException;
import vaultkit.file.DecryptResult;
import vaultkit.file.FileDecryptor;
import vaultkit.file.FileEncryptor;
import vaultkit.file.FolderZipper;
import vaultkit.file.ProgressListener;
import vaultkit.storage.EncryptedFileVaultRepository;
import vaultkit.storage.VaultRepository;

import java.io.IOException;
import java.nio.charset.StandardCharsets;
import java.nio.file.Files;
import java.nio.file.Path;
import java.util.Arrays;
import java.util.Comparator;
import java.util.Random;
import java.util.stream.Stream;
import java.util.zip.ZipEntry;
import java.util.zip.ZipOutputStream;

/**
 * Plain-Java test runner (no JUnit needed, so it runs anywhere).
 * Run: java -cp out:out-test vaultkit.SelfTest
 */
public final class SelfTest {
    private static int passed;
    private static int failed;

    private interface Body {
        void run() throws Exception;
    }

    private static void check(String name, boolean condition) {
        if (condition) {
            passed++;
            System.out.println("  PASS  " + name);
        } else {
            failed++;
            System.out.println("  FAIL  " + name);
        }
    }

    private static void expect(String name, Class<? extends Throwable> type, Body body) {
        try {
            body.run();
            failed++;
            System.out.println("  FAIL  " + name + " (no exception)");
        } catch (Throwable t) {
            if (type.isInstance(t)) {
                passed++;
                System.out.println("  PASS  " + name);
            } else {
                failed++;
                System.out.println("  FAIL  " + name + " (got " + t + ")");
            }
        }
    }

    public static void main(String[] args) throws Exception {
        Path dir = Files.createTempDirectory("vaultkit-test");
        try {
            textTests();
            fileRoundTrips(dir);
            attackTests(dir);
            folderTests(dir);
            vaultTests(dir);
        } finally {
            deleteRecursively(dir);
        }
        System.out.println("\n" + passed + " passed, " + failed + " failed");
        if (failed > 0) {
            System.exit(1);
        }
    }

    private static final char[] PW = "Correct-Horse-9!".toCharArray();
    private static final char[] BAD = "Wrong-Horse-9!!".toCharArray();
    private static final int CHUNK = 4096;

    private static void textTests() {
        System.out.println("Text");
        String message = "héllo ไทย 😀";
        String encrypted = TextCipher.encrypt(message, PW);
        check("text round trip (unicode)", safeDecrypt(encrypted).equals(message));
        check("same text encrypts differently each time", !encrypted.equals(TextCipher.encrypt(message, PW)));
        expect("text: wrong password", InvalidMasterPasswordException.class, () -> TextCipher.decrypt(encrypted, BAD));
        char[] flipped = encrypted.toCharArray();
        flipped[flipped.length - 6] = flipped[flipped.length - 6] == 'A' ? 'B' : 'A';
        expect("text: modified ciphertext", VaultkitException.class,
                () -> TextCipher.decrypt(new String(flipped), PW));
        expect("text: not base64", TamperedFileException.class, () -> TextCipher.decrypt("!!not base64!!", PW));
    }

    private static String safeDecrypt(String encrypted) {
        try {
            return TextCipher.decrypt(encrypted, PW);
        } catch (Exception e) {
            return "ERROR " + e;
        }
    }

    private static void fileRoundTrips(Path dir) throws Exception {
        System.out.println("Files: round trips");
        FileEncryptor encryptor = new FileEncryptor(CHUNK, ProgressListener.NONE);
        FileDecryptor decryptor = new FileDecryptor();
        for (int size : new int[]{0, 1, CHUNK - 1, CHUNK, CHUNK + 1, 5 * CHUNK + 17}) {
            byte[] data = new byte[size];
            new Random(size).nextBytes(data);
            Path source = dir.resolve("src-" + size);
            Path encrypted = dir.resolve("enc-" + size);
            Path restored = dir.resolve("out-" + size);
            Files.write(source, data);
            String sha = encryptor.encrypt(source, encrypted, PW);
            DecryptResult result = decryptor.decrypt(encrypted, restored, PW);
            check("round trip, " + size + " bytes",
                    Arrays.equals(data, Files.readAllBytes(restored))
                            && sha.equals(result.sha256())
                            && sha.equals(HashService.sha256Hex(source)));
        }

        Path marker = dir.resolve("marker.txt");
        Files.writeString(marker, "TOP-SECRET-MARKER ".repeat(500));
        Path markerEnc = dir.resolve("marker.vkenc");
        encryptor.encrypt(marker, markerEnc, PW);
        String raw = new String(Files.readAllBytes(markerEnc), StandardCharsets.ISO_8859_1);
        check("ciphertext does not contain the plaintext", !raw.contains("TOP-SECRET-MARKER"));

        Path again = dir.resolve("marker2.vkenc");
        encryptor.encrypt(marker, again, PW);
        check("same file encrypts differently each time",
                !Arrays.equals(Files.readAllBytes(markerEnc), Files.readAllBytes(again)));
    }

    /** 5 chunks of 4096 (last one shorter). Header = 42 + 4 + 60 = 106 bytes; each full record = 1 + 4 + 4124. */
    private static void attackTests(Path dir) throws Exception {
        System.out.println("Files: attacks");
        FileEncryptor encryptor = new FileEncryptor(CHUNK, ProgressListener.NONE);
        FileDecryptor decryptor = new FileDecryptor();
        Path source = dir.resolve("attack-src");
        byte[] data = new byte[4 * CHUNK + 3616];
        new Random(7).nextBytes(data);
        Files.write(source, data);
        Path good = dir.resolve("attack.vkenc");
        encryptor.encrypt(source, good, PW);
        byte[] bytes = Files.readAllBytes(good);

        final int header = 106;
        final int record = 1 + 4 + CHUNK + 28;
        check("layout assumption (file length)", bytes.length == header + 4 * record + (1 + 4 + 3616 + 28) + (1 + 4 + 60));

        expect("wrong password", InvalidMasterPasswordException.class,
                () -> decryptor.decrypt(good, dir.resolve("o1"), BAD));
        check("wrong password leaves no output", !Files.exists(dir.resolve("o1")));

        attack("flipped byte inside a chunk", dir, bytes, TamperedFileException.class,
                b -> b[header + record + 100] ^= 1);
        attack("swapped two chunks", dir, bytes, TamperedFileException.class, b -> {
            byte[] one = Arrays.copyOfRange(b, header + record, header + 2 * record);
            byte[] two = Arrays.copyOfRange(b, header + 2 * record, header + 3 * record);
            System.arraycopy(two, 0, b, header + record, record);
            System.arraycopy(one, 0, b, header + 2 * record, record);
        });
        attack("last-chunk flag cleared", dir, bytes, TamperedFileException.class,
                b -> b[header + 4 * record] = 0);
        attack("flipped byte in the integrity footer", dir, bytes, TamperedFileException.class,
                b -> b[b.length - 10] ^= 1);
        attack("flipped byte in the header (chunk size)", dir, bytes, VaultkitException.class,
                b -> b[23] ^= 1);
        attack("flipped byte in the salt", dir, bytes, VaultkitException.class, b -> b[8] ^= 1);
        attack("not a Vaultkit file", dir, bytes, TamperedFileException.class, b -> b[0] = 'X');

        // extra data appended
        byte[] longer = Arrays.copyOf(bytes, bytes.length + 1);
        Path extra = dir.resolve("extra.vkenc");
        Files.write(extra, longer);
        expect("extra data appended", TamperedFileException.class,
                () -> decryptor.decrypt(extra, dir.resolve("o-extra"), PW));
        check("extra data leaves no output", !Files.exists(dir.resolve("o-extra")));

        // truncation at many places, including exact record boundaries
        int[] cuts = {1, 10, 60, 105, 106, 107, 200, header + record, header + 2 * record + 3,
                bytes.length - 65 - 3649, bytes.length - 65, bytes.length - 1};
        boolean allDetected = true;
        for (int cut : cuts) {
            Path truncated = dir.resolve("cut-" + cut);
            Files.write(truncated, Arrays.copyOf(bytes, cut));
            Path out = dir.resolve("o-cut-" + cut);
            try {
                decryptor.decrypt(truncated, out, PW);
                allDetected = false;
                System.out.println("        truncation at " + cut + " was NOT detected");
            } catch (VaultkitException expected) {
                if (Files.exists(out) || Files.exists(dir.resolve("o-cut-" + cut + ".part"))) {
                    allDetected = false;
                    System.out.println("        truncation at " + cut + " left output behind");
                }
            }
        }
        check("every truncation point detected, nothing left behind", allDetected);

        Path restored = dir.resolve("attack-restored");
        decryptor.decrypt(good, restored, PW);
        check("original still decrypts after all of that", Arrays.equals(data, Files.readAllBytes(restored)));
    }

    private interface Mutation {
        void apply(byte[] bytes);
    }

    private static void attack(String name, Path dir, byte[] original, Class<? extends Throwable> type,
                               Mutation mutation) throws IOException {
        byte[] copy = original.clone();
        mutation.apply(copy);
        String id = Integer.toHexString(name.hashCode());
        Path in = dir.resolve("atk-" + id);
        Path out = dir.resolve("atk-out-" + id);
        Files.write(in, copy);
        expect(name, type, () -> new FileDecryptor().decrypt(in, out, PW));
        check(name + ": no output left", !Files.exists(out) && !Files.exists(dir.resolve("atk-out-" + id + ".part")));
    }

    private static void folderTests(Path dir) throws Exception {
        System.out.println("Folders");
        Path tree = dir.resolve("tree");
        Files.createDirectories(tree.resolve("sub/deeper"));
        Files.createDirectories(tree.resolve("empty"));
        Files.writeString(tree.resolve("a.txt"), "alpha");
        byte[] blob = new byte[10_000];
        new Random(3).nextBytes(blob);
        Files.write(tree.resolve("sub/b.bin"), blob);
        Files.writeString(tree.resolve("sub/deeper/c.txt"), "gamma");

        Path encrypted = dir.resolve("tree.vkenc");
        new FileEncryptor(CHUNK, ProgressListener.NONE).encrypt(tree, encrypted, PW);
        Path restored = dir.resolve("tree-restored");
        DecryptResult result = new FileDecryptor().decrypt(encrypted, restored, PW);
        check("folder flagged as folder", result.wasFolder());
        check("folder: files restored",
                Files.readString(restored.resolve("a.txt")).equals("alpha")
                        && Arrays.equals(blob, Files.readAllBytes(restored.resolve("sub/b.bin")))
                        && Files.readString(restored.resolve("sub/deeper/c.txt")).equals("gamma"));
        check("folder: empty directory restored", Files.isDirectory(restored.resolve("empty")));

        Files.writeString(restored.resolve("sub/keep.txt"), "keep");
        new FileDecryptor().decrypt(encrypted, restored, PW);
        check("folder: restoring over an existing folder merges without losing other files",
                Files.readString(restored.resolve("sub/keep.txt")).equals("keep")
                        && Files.readString(restored.resolve("a.txt")).equals("alpha"));
        boolean stagingLeft = false;
        try (Stream<Path> list = Files.list(dir)) {
            stagingLeft = list.anyMatch(p -> p.getFileName().toString().startsWith(".vaultkit-unzip-"));
        }
        check("folder: no staging folder left behind", !stagingLeft);

        Path evil = dir.resolve("evil.zip");
        try (ZipOutputStream zip = new ZipOutputStream(Files.newOutputStream(evil))) {
            zip.putNextEntry(new ZipEntry("../escaped.txt"));
            zip.write(1);
            zip.closeEntry();
        }
        expect("zip-slip entry is blocked", IOException.class,
                () -> FolderZipper.unzip(evil, dir.resolve("unzip-target")));
        check("zip-slip file was not written", !Files.exists(dir.resolve("escaped.txt")));
    }

    private static void vaultTests(Path dir) throws Exception {
        System.out.println("Vault");
        Path file = dir.resolve("vault.vkv");
        VaultRepository repo = new EncryptedFileVaultRepository(file);
        check("no vault yet", !repo.exists());

        Vault vault = new Vault();
        vault.add(new LoginEntry("GitHub", "alice", "s3cret-PW!".toCharArray(), "https://github.com"));
        vault.add(new SecureNote("Wifi", "router admin code 1234"));
        vault.add(new CardEntry("Test Visa", "A Student", "4111111111111111", "12/30", "123"));
        repo.save(vault, PW);
        check("vault exists after save", repo.exists());

        String raw = new String(Files.readAllBytes(file), StandardCharsets.ISO_8859_1);
        check("vault file contains no plaintext",
                !raw.contains("s3cret-PW!") && !raw.contains("GitHub") && !raw.contains("4111"));

        Vault loaded = repo.load(PW);
        check("vault reloads with all items", loaded.size() == 3);
        check("polymorphism: items keep their types",
                loaded.items().get(0) instanceof LoginEntry
                        && loaded.items().get(1) instanceof SecureNote
                        && loaded.items().get(2) instanceof CardEntry);
        check("list view masks secrets",
                !loaded.items().get(0).display().contains("s3cret-PW!")
                        && !loaded.items().get(2).display().contains("4111111111111111")
                        && loaded.items().get(2).display().contains("1111"));
        check("reveal shows the secret", loaded.items().get(0).details().contains("s3cret-PW!"));
        check("search by title", loaded.search("git").size() == 1);

        expect("vault: wrong master password", InvalidMasterPasswordException.class, () -> repo.load(BAD));

        byte[] bytes = Files.readAllBytes(file);
        bytes[bytes.length - 5] ^= 1;
        Path tampered = dir.resolve("tampered.vkv");
        Files.write(tampered, bytes);
        expect("vault: modified file", InvalidMasterPasswordException.class,
                () -> new EncryptedFileVaultRepository(tampered).load(PW));

        byte[] notVault = Files.readAllBytes(file);
        notVault[0] = 'X';
        Path wrongMagic = dir.resolve("wrongmagic.vkv");
        Files.write(wrongMagic, notVault);
        expect("vault: not a vault file", CorruptedVaultException.class,
                () -> new EncryptedFileVaultRepository(wrongMagic).load(PW));

        expect("invalid card is rejected", IllegalArgumentException.class,
                () -> new Vault().add(new CardEntry("Bad", "A", "abc", "12/30", "123")));
        expect("empty title is rejected", IllegalArgumentException.class,
                () -> new Vault().add(new SecureNote(" ", "text")));

        char[] fresh = "Another-Strong-Pass-7".toCharArray();
        repo.save(loaded, fresh);
        check("change master password: new one works", repo.load(fresh).size() == 3);
        expect("change master password: old one fails", InvalidMasterPasswordException.class, () -> repo.load(PW));
    }

    private static void deleteRecursively(Path dir) throws IOException {
        try (Stream<Path> walk = Files.walk(dir)) {
            walk.sorted(Comparator.reverseOrder()).forEach(p -> p.toFile().delete());
        }
    }
}
