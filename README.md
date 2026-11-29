# Geode

**A layered, crash-recoverable ordered byte-key/value store for Java 25 and newer.**

[![Java](https://img.shields.io/badge/JAVA-25-ffb86b?style=for-the-badge&logo=openjdk&logoColor=0b0d10&labelColor=1b1f27)](https://openjdk.org/)
[![Maven](https://img.shields.io/badge/BUILD-MAVEN-c71a36?style=for-the-badge&logo=apachemaven&logoColor=0b0d10&labelColor=1b1f27)](https://maven.apache.org/)
[![CI](https://github.com/Sifr-Dev/Geode/actions/workflows/ci.yml/badge.svg)](https://github.com/Sifr-Dev/Geode/actions/workflows/ci.yml)
[![License: MIT](https://img.shields.io/badge/LICENSE-MIT-2ea043?style=for-the-badge&labelColor=1b1f27)](LICENSE)

<img src="assets/negative-mark.svg" alt="Negative" width="56" height="56">

**English** · [العربية](README.ar.md)

## What it is

Geode is an embedded storage engine for ordered byte keys. It combines an atomic
batch write-ahead log, copy-on-write sorted state, stable snapshots, bounded
scans and explicit compaction behind a small Java interface. It is an early
`0.x` durability base for storage experiments, not a general-purpose SQL
database.

## Current capabilities

- **Atomic batch WAL with CRC-32 framing.** One frame is one batch; torn tails
  are discarded while corruption inside written data stays fatal.
  Proof: `core/src/main/java/dev/sifr/geode/Format.java`,
  `FormatTest.logRoundTripsBinaryMutations`, `FormatTest.segmentRejectsCorruption`.
- **Recovery at every cut point of an append, in both tear shapes.** The tests
  enumerate each truncation offset rather than sampling one.
  Proof: `WalRecoveryFaultTest.everyTornAppendOverZeroTailReopensWithPriorBatchIntact`,
  `WalRecoveryFaultTest.interruptedBatchIsAtomicUnderBothTearShapes`.
- **Single-writer, concurrent-reader publication.** Immutable sorted state is
  published to readers; a second process cannot take the store lease.
  Proof: `GeodeEngineTest.concurrentReadersObserveCompleteValues`,
  `GeodeEngineTest.secondProcessCannotAcquireStoreLease`.
- **Stable snapshots and detached scan results.** Reads never expose reusable
  internal buffers, and inputs are copied.
  Proof: `GeodeEngineTest.snapshotIsStableAndInputsAreOwned`.
- **Explicit compaction into a checksummed sorted segment.** The manifest swap
  selects one consistent generation and survives reopen.
  Proof: `GeodeEngineTest.compactionPreservesDataAcrossReopen`,
  `GeodeEngineTest.uncommittedGenerationCannotReplaceCommittedManifest`.
- **Crash-safe manifest and generation handling.** A segment from another
  generation is rejected, and a failed open releases the lease.
  Proof: `GeodeEngineTest.manifestRejectsSegmentFromAnotherGeneration`,
  `GeodeEngineTest.failedOpenReleasesStoreLease`.
- **Deterministic model check against a reference map.** A 1,500-step
  randomized model run compares every observable operation.
  Proof: `RandomizedModelTest.deterministicOperationModelMatchesReferenceMap`.
- **CLI:** `put`, `get`, `delete`, `scan`, and `compact`.
  Proof: `core/src/main/java/dev/sifr/geode/cli/Main.java`.

## Quick start

Requirements: JDK 25+ and Maven 3.10+.

```sh
git clone https://github.com/Sifr-Dev/Geode.git
cd Geode
JAVA_HOME=/usr/lib/jvm/java-25-openjdk mvn clean verify

java -jar core/target/geode-0.1.0.jar /tmp/geode-data put greeting hello
java -jar core/target/geode-0.1.0.jar /tmp/geode-data get greeting   # hello
java -jar core/target/geode-0.1.0.jar /tmp/geode-data scan a z       # hex entries
java -jar core/target/geode-0.1.0.jar /tmp/geode-data compact
```

Library use:

```java
try (Geode db = Geode.open(Path.of("data"))) {
    db.put("hello".getBytes(UTF_8), "world".getBytes(UTF_8));
    Optional<byte[]> value = db.get("hello".getBytes(UTF_8));
}
```

Keys are non-empty unsigned byte strings. Inputs and outputs are copied. Empty
scan ranges and negative limits are rejected. Close snapshots, scans and the
store; do not share one store between processes.

## Verification

Executed on 2026-11-29 with OpenJDK 25.0.5.1 and 27.0.1.1 (Maven 3.10.0,
Linux x86-64):

```sh
JAVA_HOME=/usr/lib/jvm/java-25-openjdk mvn --batch-mode clean verify
```

Observed on both JDKs: `BUILD SUCCESS`, 21 tests, 0 failures, 0 errors, 0 skipped
(3 format, 1 randomized model, 12 engine, 5 WAL fault-injection). The reactor
also builds the JMH benchmark module.

The CLI smoke path above was executed against `core/target/geode-0.1.0.jar`:
`put greeting hello`, then `get greeting` printed `hello`, `scan a z` printed
`6772656574696e67 68656c6c6f`, and `compact` preserved both entries.

## Architecture

```text
core/src/main/java/dev/sifr/geode
  Geode.java             public store interface
  GeodeOptions.java      directory, durability, size and verification options
  GeodeEngine.java       lease, WAL append, state publication, compaction
  Format.java            WAL frame and sorted-segment encoding, CRC-32
  StorageState.java      immutable ordered state and manifest/generation files
  Snapshot.java          point-in-time read view
  Scan.java / StateScan.java  bounded lexicographic iteration
  Entry.java / Mutation.java  value and batch records
  cli/Main.java          put/get/delete/scan/compact entry point
benchmarks               JMH harness (no comparative claim yet)
docs/FORMAT.md           byte-level storage format, version 1
```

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

## Roadmap (NOT IMPLEMENTED)

- Tiered LSM storage with a block cache.
- MVCC transactions and multi-writer coordination.
- Automatic format migration.
- Segment reclamation and compaction scheduling.
- Authenticated storage / tamper evidence.
- Comparative benchmarks against SQLite and RocksDB with a documented method.

## Documentation languages

- English: this file
- Arabic: [README.ar.md](README.ar.md), [docs/ar/FORMAT.md](docs/ar/FORMAT.md),
  [docs/ar/ENGINEERING.md](docs/ar/ENGINEERING.md),
  [docs/ar/decisions/0001-storage-model.md](docs/ar/decisions/0001-storage-model.md)

## License

MIT; see [LICENSE](LICENSE).
