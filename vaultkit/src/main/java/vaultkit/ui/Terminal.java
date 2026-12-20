package vaultkit.ui;

import java.io.BufferedReader;
import java.io.Console;
import java.io.IOException;
import java.io.InputStreamReader;

/** Small wrapper around console input so the menus stay readable. */
final class Terminal {
    /** Thrown when standard input is closed (Ctrl+D / Ctrl+Z, or the end of piped input). */
    static final class EndOfInput extends RuntimeException {
        private static final long serialVersionUID = 1L;
    }

    private final Console console = System.console();
    private final BufferedReader reader = new BufferedReader(new InputStreamReader(System.in));
    private boolean warnedAboutEcho;

    void println(String text) {
        System.out.println(text);
    }

    /** Reads a trimmed line. */
    String ask(String prompt) {
        return readRaw(prompt).trim();
    }

    /** Reads a password without echo when a real console is available. Not trimmed. */
    char[] askPassword(String prompt) {
        if (console != null) {
            char[] password = console.readPassword("%s", prompt);
            if (password == null) {
                throw new EndOfInput();
            }
            return password;
        }
        if (!warnedAboutEcho) {
            println("(no console detected: what you type will be visible)");
            warnedAboutEcho = true;
        }
        return readRaw(prompt).toCharArray();
    }

    private String readRaw(String prompt) {
        try {
            String line;
            if (console != null) {
                line = console.readLine("%s", prompt);
            } else {
                System.out.print(prompt);
                System.out.flush();
                line = reader.readLine();
            }
            if (line == null) {
                throw new EndOfInput();
            }
            return line;
        } catch (IOException e) {
            throw new EndOfInput();
        }
    }
}
