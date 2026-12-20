package vaultkit.ui;

import vaultkit.file.ProgressListener;

/** Observer that draws a 20-step progress bar on one terminal line. */
public final class ConsoleProgressBar implements ProgressListener {
    private final String label;
    private int lastPercent = -1;

    public ConsoleProgressBar(String label) {
        this.label = label;
    }

    @Override
    public void onProgress(long bytesDone, long bytesTotal) {
        int percent = bytesTotal <= 0 ? 100 : (int) Math.min(100, bytesDone * 100 / bytesTotal);
        if (percent == lastPercent) {
            return;
        }
        lastPercent = percent;
        int filled = percent / 5;
        System.out.print("\r" + label + " [" + "#".repeat(filled) + "-".repeat(20 - filled) + "] " + percent + "%");
        if (percent == 100) {
            System.out.println();
        }
        System.out.flush();
    }
}
