package vaultkit.generator;

import java.security.SecureRandom;

/** Words from a fixed list, joined with a separator (easy to type, hard to guess). */
public final class PassphraseStrategy implements GenerationStrategy {
    public static final int DEFAULT_WORDS = 5;
    public static final String DEFAULT_SEPARATOR = "-";

    private static final String[] WORDS = {
            "amber", "anchor", "apple", "arrow", "atlas", "autumn", "bacon", "badge", "baker", "bamboo",
            "banjo", "basil", "beacon", "berry", "bison", "blanket", "blossom", "breeze", "bridge", "bronze",
            "bubble", "bucket", "cactus", "camera", "candle", "canvas", "canyon", "carrot", "castle", "cedar",
            "cello", "cherry", "chisel", "cinder", "circus", "clover", "cobalt", "comet", "compass", "copper",
            "coral", "cotton", "crater", "cricket", "crystal", "daisy", "dapper", "delta", "desert", "diamond",
            "dolphin", "donut", "dragon", "drift", "drum", "dune", "eagle", "ember", "emerald", "engine",
            "fabric", "falcon", "feather", "fern", "fiddle", "field", "fig", "flame", "flint", "forest",
            "fossil", "fox", "frost", "galaxy", "garden", "garnet", "ginger", "glacier", "globe", "glove",
            "granite", "grape", "grass", "harbor", "hazel", "heron", "honey", "horizon", "indigo", "island",
            "ivory", "jacket", "jaguar", "jasmine", "jelly", "jungle", "kettle", "kiwi", "koala", "lagoon",
            "lantern", "lemon", "lilac", "linen", "lizard", "lobster", "lotus", "lunar", "magnet", "mango",
            "maple", "marble", "meadow", "melon", "meteor", "mint", "mirror", "monkey", "moon", "moss",
            "mountain", "nectar", "needle", "nickel", "night", "noble", "noodle", "nutmeg", "oasis", "ocean",
            "olive", "onion", "onyx", "opal", "orbit", "otter", "owl", "oyster", "paddle", "palace",
            "panda", "papaya", "parrot", "peach", "pebble", "pepper", "petal", "piano", "pigeon", "pillow",
            "pilot", "pine", "planet", "plum", "pocket", "polar", "poppy", "prairie", "pretzel", "pumpkin",
            "quartz", "quilt", "rabbit", "radar", "rainbow", "raven", "ribbon", "river", "robin", "rocket",
            "rose", "ruby", "saddle", "saffron", "sailor", "salmon", "sand", "sapphire", "scarf", "shadow",
            "silver", "siren", "sketch", "slate", "smile", "snow", "solar", "sparrow", "spice", "spring",
            "spruce", "star", "stone", "storm", "strawberry", "summer", "sunset", "swan", "table", "teapot",
            "temple", "tiger", "timber", "tomato", "topaz", "torch", "tower", "tulip", "tundra", "turtle",
            "umbrella", "valley", "velvet", "violet", "volcano", "walnut", "water", "willow", "window", "winter",
            "wolf", "wonder", "yarrow", "yogurt", "zebra", "zephyr"
    };

    private final int words;
    private final String separator;
    private final SecureRandom random = new SecureRandom();

    public PassphraseStrategy() {
        this(DEFAULT_WORDS, DEFAULT_SEPARATOR);
    }

    public PassphraseStrategy(int words, String separator) {
        if (words < 2) {
            throw new IllegalArgumentException("Use at least two words");
        }
        if (separator == null || separator.isBlank()) {
            throw new IllegalArgumentException("A separator is required");
        }
        this.words = words;
        this.separator = separator;
    }

    @Override
    public String generate() {
        StringBuilder out = new StringBuilder();
        for (int i = 0; i < words; i++) {
            if (i > 0) {
                out.append(separator);
            }
            out.append(WORDS[random.nextInt(WORDS.length)]);
        }
        return out.toString();
    }
}
