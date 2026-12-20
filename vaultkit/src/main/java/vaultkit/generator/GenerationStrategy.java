package vaultkit.generator;

/** Strategy pattern: anything that can produce a new secret. */
public interface GenerationStrategy {
    String generate();
}
