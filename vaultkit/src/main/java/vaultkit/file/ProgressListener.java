package vaultkit.file;

/** Observer for long-running file operations (Observer pattern). */
@FunctionalInterface
public interface ProgressListener {
    ProgressListener NONE = (done, total) -> {
    };

    void onProgress(long bytesDone, long bytesTotal);
}
