# Geode

**An embedded, crash-recoverable ordered byte-key/value store for Java 25+.**

[![Java](https://img.shields.io/badge/JAVA-25-ffb86b?style=for-the-badge&logo=openjdk&logoColor=0b0d10&labelColor=1b1f27)](https://openjdk.org/)
[![Maven](https://img.shields.io/badge/BUILD-MAVEN-c71a36?style=for-the-badge&logo=apachemaven&logoColor=0b0d10&labelColor=1b1f27)](https://maven.apache.org/)
[![CI](https://github.com/Sifr-Dev/Geode/actions/workflows/ci.yml/badge.svg)](https://github.com/Sifr-Dev/Geode/actions/workflows/ci.yml)
[![License: MIT](https://img.shields.io/badge/LICENSE-MIT-2ea043?style=for-the-badge&labelColor=1b1f27)](LICENSE)

**English** · [العربية](README.ar.md)

## What it is

Geode is an embedded storage engine for ordered byte keys. It is an early `0.x`
durability base for storage experiments, not a general-purpose SQL database. It
combines an atomic batch write-ahead log, copy-on-write sorted state, stable
snapshots, bounded scans and explicit compaction behind a small Java interface.

## Install

```sh
git clone https://github.com/Sifr-Dev/Geode.git
cd Geode
mvn clean verify
```

The build produces `core/target/geode-*.jar`. The GitHub Release attaches the
same jar; there is no Maven Central coordinate yet.

Requirements: JDK 25+ and Maven 3.10+.

## Use it as a library

```java
try (Geode db = Geode.open(Path.of("data"))) {
    db.put("hello".getBytes(UTF_8), "world".getBytes(UTF_8));
    Optional<byte[]> value = db.get("hello".getBytes(UTF_8));
}
```

Keys are non-empty unsigned byte strings. Inputs and outputs are copied. Empty
scan ranges and negative limits are rejected. Close snapshots, scans and the
store; do not share one store between processes.

## Command line

```sh
java -jar core/target/geode-*.jar /tmp/geode-data put greeting hello
java -jar core/target/geode-*.jar /tmp/geode-data get greeting   # hello
java -jar core/target/geode-*.jar /tmp/geode-data scan a z       # hex entries
java -jar core/target/geode-*.jar /tmp/geode-data compact
```

## Current capabilities

- **Atomic batch WAL with CRC-32 framing.** One frame is one batch; torn tails
  are discarded while corruption inside written data stays fatal.
- **Recovery at every cut point of an append**, in both tear shapes. The tests
  enumerate each truncation offset rather than sampling one.
- **Single-writer, concurrent-reader publication.** Immutable sorted state is
  published to readers; a second process cannot take the store lease.
- **Stable snapshots and detached scan results.** Reads never expose reusable
  internal buffers, and inputs are copied.
- **Explicit compaction into a checksummed sorted segment.** The manifest swap
  selects one consistent generation and survives reopen.
- **Crash-safe manifest and generation handling.** A segment from another
  generation is rejected, and a failed open releases the lease.
- **Deterministic model check against a reference map.** A 1,500-step
  randomized model run compares every observable operation.
- **CLI:** `put`, `get`, `delete`, `scan` and `compact`.

The test behind each item is listed in [docs/VERIFICATION.md](docs/VERIFICATION.md).

## Verification

On my machine (OpenJDK 25.0.5.1 and 27.0.1.1, Maven 3.10.0, Linux x86-64):

```sh
mvn --batch-mode clean verify
```

Both JDKs report `BUILD SUCCESS`, 21 tests, 0 failures, 0 errors, 0 skipped:
3 format, 1 randomized model, 12 engine and 5 WAL fault-injection tests. The
reactor also builds the JMH benchmark module. The CLI smoke path was run against
the packaged jar: `put greeting hello`, then `get greeting` printed `hello`,
`scan a z` printed `6772656574696e67 68656c6c6f`, and `compact` preserved both
entries. The per-test breakdown is in
[docs/VERIFICATION.md](docs/VERIFICATION.md).

## Architecture

The engine is `core/src/main/java/dev/sifr/geode`: `Geode` is the public
interface, `GeodeEngine` owns the lease, WAL append, state publication and
compaction, `Format` encodes WAL frames and sorted segments with CRC-32, and
`Snapshot`/`Scan` provide point-in-time reads. The byte-level format is in
[docs/FORMAT.md](docs/FORMAT.md); the engine detail and recorded decisions are in
[docs/ENGINEERING.md](docs/ENGINEERING.md).

## Benchmarks

No comparative benchmark is published. The JMH module runs, but a valid claim
still needs recorded JDK, GC, heap, filesystem, durability mode, dataset and
cache state. In-memory lookup must not be conflated with durable writes.

## Limitations

- This milestone uses a full sorted map and full-state compaction, not a tiered
  LSM, MVCC transaction system or block cache.
- CRC-32 detects accidental corruption; it does not authenticate files.
- A partial final WAL frame is discarded. Malformed interior data is fatal.
- Atomic replacement and directory-force support are required; crash semantics
  still depend on the filesystem and device.
- Old generation files are kept for diagnostics, so repeated compaction grows
  disk usage until a reclamation policy exists.
- `FLUSH_ONLY` acknowledges operating-system-buffered writes and may lose
  acknowledged mutations on power failure. `SYNC` forces each batch.

## What it does not do

Geode does not provide a tiered LSM or a block cache, MVCC transactions or
multi-writer coordination, automatic format migration, segment reclamation or
compaction scheduling, authenticated storage, or a comparative benchmark against
SQLite and RocksDB.

## Documentation languages

- English: this file
- Arabic: [README.ar.md](README.ar.md), [docs/ar/FORMAT.md](docs/ar/FORMAT.md),
  [docs/ar/ENGINEERING.md](docs/ar/ENGINEERING.md),
  [docs/ar/decisions/0001-storage-model.md](docs/ar/decisions/0001-storage-model.md)

## License

MIT; see [LICENSE](LICENSE).
