<p align="center"><img src="assets/brand/product.svg" alt="Geode" width="64" height="64"></p>

# Geode

**An embedded, crash-recoverable ordered byte-key/value store for Java 25 and newer.**

[![Java](https://img.shields.io/badge/JAVA-25-ffb86b?style=for-the-badge&logo=openjdk&logoColor=0b0d10&labelColor=1b1f27)](https://openjdk.org/)
[![Maven](https://img.shields.io/badge/BUILD-MAVEN-c71a36?style=for-the-badge&logo=apachemaven&logoColor=0b0d10&labelColor=1b1f27)](https://maven.apache.org/)
[![CI](https://github.com/Sifr-Dev/Geode/actions/workflows/ci.yml/badge.svg)](https://github.com/Sifr-Dev/Geode/actions/workflows/ci.yml)
[![License: MIT](https://img.shields.io/badge/LICENSE-MIT-2ea043?style=for-the-badge&labelColor=1b1f27)](LICENSE)

**English** · [العربية](README.ar.md)

## What it is

Geode is a storage engine that runs inside your JVM and owns one directory on
local disk. It stores byte keys in unsigned lexicographic order and returns
byte values. There is no server, no network protocol and no separate process to
supervise.

The engine keeps the whole live data set as an immutable sorted map in memory,
publishes each new version to readers, and records every mutation in an atomic
write-ahead log before acknowledging it. Reads are in-heap map lookups. Writes
are one append plus, in the default mode, one `fdatasync`. Compaction rewrites
the live set into a checksummed sorted segment and switches the manifest in a
single atomic rename.

It suits applications that need a small, durable, ordered map of their own:
local indexes, write journals, checkpoint state, metadata that must survive a
kill. It is a storage component, not a database product.

## The durability guarantee

`SYNC` is the default. When `put`, `delete` or `write` returns normally, the
batch is on stable storage. A process kill or a power loss that the device
honours cannot remove it. The store reaches that state in this order:

1. The batch is encoded as one WAL frame: length, mutation count, mutations,
   CRC-32 of the frame body.
2. The frame is appended at the logical end of the log, inside a preallocated
   window, and the log file is forced with `FileChannel.force(false)`.
3. Only then does the call return and the new state become visible to readers.

`FLUSH_ONLY` skips step 2's force. The batch survives a process kill because it
is already in the operating system's page cache, and it can be lost on power
failure.

Recovery is built to match that promise exactly:

- **A complete batch is replayed.** Frames are validated with CRC-32 and
  applied in append order.
- **An interrupted append is discarded.** The log is preallocated with zero
  filler, so the file length is not the amount of written data. A final frame
  that is not fully covered by written bytes was never acknowledged and is
  dropped.
- **Damage inside written data is fatal.** A frame that fails validation inside
  the bytes that were written is not silently skipped, because skipping it
  would lose an acknowledged batch without a signal. The open fails and the
  bytes stay untouched.
- **A torn checksum is distinguished from corrupted data.** Bytes past the last
  written byte are filler. A checksum cut mid-field is accepted as an
  interrupted append only when the written prefix matches the recomputed
  checksum; any other mismatch is damage.

Every open checkpoints the recovered state into a new segment, manifest and WAL
generation. A store therefore never appends behind a damaged tail and never
replays a log it has already checkpointed.

Compaction has the same shape: the new segment and WAL are written and forced
under temporary names, then one atomic `MANIFEST` replacement selects the new
generation, then the directory is forced. A crash at any point leaves either
the old generation or the new one, never a mix.

The crash test kills a JVM with `SIGKILL` after 200 acknowledged `SYNC` writes
over 5,000 pre-existing entries, reopens the store, and finds every entry and
every acknowledged write, with a 42.7 ms recovery. See
[docs/VERIFICATION.md](docs/VERIFICATION.md).

## Quick start

Requirements: JDK 25 or newer and Maven 3.10 or newer.

```sh
git clone https://github.com/Sifr-Dev/Geode.git
cd Geode
mvn -q package
java -jar core/target/geode-0.1.1.jar ./data put greeting hello
java -jar core/target/geode-0.1.1.jar ./data get greeting
```

The last command prints `hello`. `mvn -q package` runs the full test suite.

## Use it as a library

The jar is self-contained: it has no runtime dependencies and no service
loader. Put `core/target/geode-0.1.1.jar` on the classpath, or install
`dev.sifr:geode:0.1.1` into your local Maven repository with `mvn install`.

```java
import static java.nio.charset.StandardCharsets.UTF_8;

import dev.sifr.geode.Geode;
import java.nio.file.Path;

public class Example {
    public static void main(String[] args) throws Exception {
        try (Geode db = Geode.open(Path.of("data"))) {
            db.put("hello".getBytes(UTF_8), "world".getBytes(UTF_8));
            System.out.println(new String(db.get("hello".getBytes(UTF_8)).orElseThrow(), UTF_8));
        }
    }
}
```

That program prints `world`. Compile it with
`javac -cp core/target/geode-0.1.1.jar Example.java` and run it with
`java -cp core/target/geode-0.1.1.jar:. Example`.

Batches, snapshots and scans:

```java
import static java.nio.charset.StandardCharsets.UTF_8;
import static java.util.List.of;

import dev.sifr.geode.Entry;
import dev.sifr.geode.Geode;
import dev.sifr.geode.GeodeOptions;
import dev.sifr.geode.Mutation;
import dev.sifr.geode.Scan;
import dev.sifr.geode.Snapshot;
import java.nio.file.Path;

GeodeOptions options = GeodeOptions.builder(Path.of("data"))
        .durability(GeodeOptions.Durability.SYNC)
        .maxLiveBytes(64L * 1024 * 1024)
        .build();

try (Geode db = Geode.open(options)) {
    db.write(of(
            Mutation.put("a".getBytes(UTF_8), "1".getBytes(UTF_8)),
            Mutation.delete("old".getBytes(UTF_8))));

    try (Snapshot snapshot = db.snapshot();
         Scan scan = snapshot.scan("a".getBytes(UTF_8), "z".getBytes(UTF_8), 100)) {
        while (scan.next()) {
            Entry entry = scan.entry();
            // key() and value() return detached copies
        }
    }
}
```

`write` applies its mutations in iteration order as one WAL frame: either the
whole batch is durable or none of it is. `put` and `delete` are one-mutation
batches. A snapshot is a fixed point in time that later writes do not change.
A scan walks `[from, to)` with a non-negative limit. Inputs are copied on the
way in and results are copied on the way out.

## Command line

```
usage: geode DIRECTORY put KEY VALUE | get KEY | delete KEY | scan FROM TO | compact
```

```sh
java -jar core/target/geode-0.1.1.jar ./data put greeting hello
java -jar core/target/geode-0.1.1.jar ./data get greeting     # hello
java -jar core/target/geode-0.1.1.jar ./data scan a z         # hex entries
java -jar core/target/geode-0.1.1.jar ./data delete greeting
java -jar core/target/geode-0.1.1.jar ./data compact
```

`scan` prints keys and values as hexadecimal, from `FROM` inclusive to `TO`
exclusive, at most 1,000 entries. `get` exits with status 3 when the key is
absent. Every command opens the store, performs one operation and closes it;
each open checkpoints, so the command line is an administration client, not a
bulk loader.

## What it is not

- **Not a server.** There is no socket, no wire protocol and no daemon. Geode is
  a library that runs in the calling process.
- **No replication.** No consensus, no followers, no failover, no cross-node
  consistency. One directory belongs to one process at a time, enforced by a
  file lease.
- **No SQL.** No tables, no query language, no joins, no secondary indexes. The
  interface is a sorted byte-key map plus bounded scans.
- **No multi-writer coordination.** Writers are serialized inside one process.
  A second process that opens the same directory gets an error.
- **No transactions across calls.** One `write` batch is atomic. There is no
  begin, commit or rollback spanning several calls.
- **No encryption or authentication.** Protect the directory with file
  permissions. CRC-32 detects accidental corruption, not tampering.

## Limits

The full list is in [docs/LIMITS.md](docs/LIMITS.md). The ones that decide
whether Geode fits:

- the live data set is held in memory, bounded by `maxLiveBytes` (16 MiB by
  default);
- compaction rewrites the whole live set and blocks writers while it runs;
- old generations are retained, so every open and every compaction adds a
  segment and a 1 MiB WAL to the directory;
- durability depends on a filesystem that supports atomic rename and directory
  force, and on a device that honours its cache flush.

## Documentation

- [docs/ARCHITECTURE.md](docs/ARCHITECTURE.md): log structure, recovery,
  compaction, concurrency.
- [docs/FORMAT.md](docs/FORMAT.md): byte-level format version 1.
- [docs/VERIFICATION.md](docs/VERIFICATION.md): what the tests prove and how to
  run them.
- [docs/BENCHMARKS.md](docs/BENCHMARKS.md): measured throughput and latency on
  this machine.
- [docs/LIMITS.md](docs/LIMITS.md): the operating envelope.
- [CHANGELOG.md](CHANGELOG.md): release history.

<p align="center"><picture><source media="(prefers-color-scheme: light)" srcset="assets/brand/lockup-horizontal-light.svg"><img src="assets/brand/lockup-horizontal-dark.svg" alt="Sifr" width="240"></picture><br><sub><a href="https://sifr.is-a.dev/p/geode/">Geode</a> · part of <a href="https://sifr.is-a.dev">Sifr</a> · <a href="assets/brand/README.md">Brand assets</a></sub></p>

## License

MIT, copyright 2026 Mohamed Salahy. See [LICENSE](LICENSE).
