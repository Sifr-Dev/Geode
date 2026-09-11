# Verification

English | [العربية](ar/VERIFICATION.md)

## Run it

From the repository root, with JDK 25 or newer and Maven 3.10 or newer:

```sh
mvn -q clean verify
```

On this machine (OpenJDK 25.0.5.1 and 27.0.1.1, Maven 3.10.0, Linux x86-64,
XFS) both JDKs report `BUILD SUCCESS` with 23 tests, 0 failures, 0 errors, 0
skipped:

| Test class | Tests | Time (JDK 27) |
|---|---:|---:|
| `FormatTest` | 3 | 0.09 s |
| `GeodeEngineTest` | 14 | 2.06 s |
| `RandomizedModelTest` | 1 | 1.80 s |
| `WalRecoveryFaultTest` | 5 | 1.81 s |

`mvn -q clean verify` builds the library only. The measurement harness is built
with `mvn -q -Pbenchmarks clean verify`.

## What each class proves

### `FormatTest`

| Test | Claim |
|---|---|
| `logRoundTripsBinaryMutations` | Binary keys with zero and 0xFF bytes survive framing and replay; put and delete round-trip |
| `segmentUsesDocumentedLittleEndianEncoding` | The segment header and entry lengths match the documented little-endian layout byte for byte |
| `segmentRejectsCorruption` | A flipped byte in a committed segment fails the checksum |

### `GeodeEngineTest`

| Test | Claim |
|---|---|
| `persistsOrderedEntriesAndDeletes` | Ordering is unsigned lexicographic, deletes persist, data survives close and reopen |
| `snapshotIsStableAndInputsAreOwned` | A snapshot does not move under later writes; caller arrays are copied; a closed snapshot refuses reads |
| `compactionPreservesDataAcrossReopen` | Compaction keeps all 100 entries and the store accepts writes afterwards |
| `truncatedTailDoesNotLosePreviousFrames` | Cutting the last frame keeps earlier batches |
| `everyTruncatedTailOffsetRecoversOnlyCompleteBatches` | Every truncation offset of a two-batch log recovers exactly the complete batches, and each recovered store accepts and keeps a new write |
| `atomicBatchSurvivesTruncationWithoutPartialVisibility` | A truncated two-mutation batch exposes neither mutation |
| `uncommittedGenerationCannotReplaceCommittedManifest` | Files from a generation the manifest does not name are ignored |
| `manifestRejectsSegmentFromAnotherGeneration` | A segment whose checksum does not match the manifest fails the open |
| `failedOpenReleasesStoreLease` | A failed open releases the lease, so a corrected directory can be opened |
| `secondProcessCannotAcquireStoreLease` | A second open of the same directory fails while the first holds the lease |
| `concurrentReadersObserveCompleteValues` | Four reader threads see complete values while 100 writes run |
| `rejectsInvalidLimitsAndOperations` | Empty keys, inverted scan ranges and null values are rejected |
| `rejectedBatchLeavesTheStoreUnchanged` | A batch with an invalid mutation applies none of its valid mutations, and the store stays writable |
| `liveByteLimitRejectsTheBatchAndKeepsTheStoreUsable` | A batch beyond `maxLiveBytes` is rejected, the live state is unchanged, and deletes followed by a new write succeed |

### `RandomizedModelTest`

`deterministicOperationModelMatchesReferenceMap` runs 1,500 deterministic
operations (put, delete, five-mutation batch, compact) against a reference
`TreeMap` and compares every live key, every scan result and the state after a
fresh reopen.

### `WalRecoveryFaultTest`

| Test | Claim |
|---|---|
| `everyTornAppendOverZeroTailReopensWithPriorBatchIntact` | Every cut point of an append, written over the preallocated zero tail, drops only the interrupted batch; the earlier batch survives and the store accepts new writes |
| `tornLengthFieldRecoversWhenOnlyFillerFollows` | A half-written frame header followed by filler is treated as an interrupted append |
| `corruptedDurableFrameStaysFatal` | A damaged checksum inside written data fails the open instead of losing an acknowledged batch |
| `corruptedDurablePayloadStaysFatal` | A damaged payload byte inside written data fails the open |
| `interruptedBatchIsAtomicUnderBothTearShapes` | Truncation and zero-filler tearing agree: both mutations of a batch appear or neither does |

The two cut-point tests enumerate every byte offset, not a sample. The log in
those tests is 1 MiB per candidate store, which is why the suite writes several
hundred megabytes of scratch data and why the scratch directory is placed under
`core/target/test-tmp` instead of the platform temporary directory.

## Command line smoke test

Run against `core/target/geode-0.1.1.jar`:

```sh
java -jar core/target/geode-0.1.1.jar ./data put greeting hello
java -jar core/target/geode-0.1.1.jar ./data get greeting
java -jar core/target/geode-0.1.1.jar ./data scan a z
java -jar core/target/geode-0.1.1.jar ./data compact
java -jar core/target/geode-0.1.1.jar ./data get greeting
```

Output:

```
hello
6772656574696e67 68656c6c6f
hello
```

`scan a z` prints the key `greeting` and the value `hello` as hexadecimal.
`compact` preserves both.

## Crash test

`RecoveryRunner` starts a child JVM, waits for 200 acknowledged `SYNC` writes
over 5,000 existing entries, kills it with `SIGKILL`, then reopens the store and
reads every key. The full matrix script runs it; the last lines of its output
are:

```json
{"workload":"reopen_verify","entries":20000,"elapsed_ms":94.350,"per_entry_us":4.717}
{"workload":"crash_recovery","pre_existing":5000,"acked":200,"lost_acknowledged":0,"recovery_ms":42.710}
{"bytes_on_disk":4591048}
```

The crash test asserts, not just prints: a missing pre-existing key or a missing
acknowledged write fails the run. The matrix command that produces these lines
is in [BENCHMARKS.md](BENCHMARKS.md).

## Not covered

- **Power loss.** The crash test sends `SIGKILL`, which removes the process but
  not the page cache. Device cache behaviour under real power loss is outside
  what a JVM test can exercise.
- **Filesystem matrix.** All tests and measurements run on XFS. Atomic rename
  and directory force are checked by behaviour, not on every filesystem.
- **I/O error injection.** The suite has no hook to fail `write`, `force` or
  `rename` at a chosen step, so the failed-state paths are reached through
  ordinary errors and the torn-append tests.
- **Cross-process contention.** The lease test takes a second lock in the same
  JVM, which produces the same `FileLock` conflict another process produces.
  The automated suite does not start a competing JVM.
- **Format migration.** Version 1 is the only format, so there is nothing to
  migrate and no golden fixture from an older version.
