package dev.sifr.geode;

import java.io.IOException;
import java.nio.file.Files;
import java.nio.file.Path;
import java.util.Comparator;
import java.util.stream.Stream;

/**
 * Per-test scratch directory under the build directory. JUnit's {@code @TempDir}
 * resolves against the platform temporary directory, which on this project can
 * be memory-backed and small; the storage tests copy multi-megabyte stores once
 * per cut point.
 */
final class TestDirectory {
    private static final String PROPERTY = "geode.test.tmpdir";

    static Path create() throws IOException {
        Path base = Path.of(System.getProperty(PROPERTY, System.getProperty("java.io.tmpdir"))).toAbsolutePath();
        Files.createDirectories(base);
        return Files.createTempDirectory(base, "geode-test-");
    }

    static void delete(Path root) {
        if (root == null) return;
        try (Stream<Path> paths = Files.walk(root)) {
            paths.sorted(Comparator.reverseOrder()).forEach(path -> {
                try { Files.deleteIfExists(path); } catch (IOException ignored) { }
            });
        } catch (IOException ignored) { }
    }

    private TestDirectory() { }
}
