package vaultkit.generator;

/** Delegation: the generator asks a {@link GenerationStrategy} to produce the secret. */
public final class PasswordGenerator {
    private final GenerationStrategy strategy;

    public PasswordGenerator(GenerationStrategy strategy) {
        if (strategy == null) {
            throw new IllegalArgumentException("A generation strategy is required");
        }
        this.strategy = strategy;
    }

    public PasswordGenerator() {
        this(new RandomPasswordStrategy());
    }

    public String generate() {
        return strategy.generate();
    }

    public static String randomPassword() {
        return new PasswordGenerator().generate();
    }

    public static String passphrase() {
        return new PasswordGenerator(new PassphraseStrategy()).generate();
    }
}
