package vaultkit.generator;

import java.security.SecureRandom;
import java.util.ArrayList;
import java.util.Collections;
import java.util.List;

/**
 * Random password that includes at least one character from every enabled class,
 * filled with {@link SecureRandom} (never {@code java.util.Random}).
 */
public final class RandomPasswordStrategy implements GenerationStrategy {
    public static final String LOWERCASE = "abcdefghijklmnopqrstuvwxyz";
    public static final String UPPERCASE = "ABCDEFGHIJKLMNOPQRSTUVWXYZ";
    public static final String DIGITS = "0123456789";
    public static final String SYMBOLS = "!@#$%^&*()-_=+[]{};:,.?/";
    public static final int DEFAULT_LENGTH = 20;

    private final int length;
    private final String alphabet;
    private final List<String> classes;
    private final SecureRandom random = new SecureRandom();

    public RandomPasswordStrategy() {
        this(DEFAULT_LENGTH, true, true, true, true);
    }

    public RandomPasswordStrategy(int length, boolean lower, boolean upper, boolean digits, boolean symbols) {
        List<String> enabled = new ArrayList<>();
        if (lower) {
            enabled.add(LOWERCASE);
        }
        if (upper) {
            enabled.add(UPPERCASE);
        }
        if (digits) {
            enabled.add(DIGITS);
        }
        if (symbols) {
            enabled.add(SYMBOLS);
        }
        if (enabled.isEmpty()) {
            throw new IllegalArgumentException("Enable at least one character type");
        }
        if (length < enabled.size()) {
            throw new IllegalArgumentException("Length must be at least " + enabled.size());
        }
        this.length = length;
        this.classes = List.copyOf(enabled);
        this.alphabet = String.join("", enabled);
    }

    @Override
    public String generate() {
        List<Character> chars = new ArrayList<>(length);
        for (String type : classes) {
            chars.add(pick(type));
        }
        while (chars.size() < length) {
            chars.add(pick(alphabet));
        }
        Collections.shuffle(chars, random);
        StringBuilder out = new StringBuilder(length);
        chars.forEach(out::append);
        return out.toString();
    }

    private char pick(String from) {
        return from.charAt(random.nextInt(from.length()));
    }
}
