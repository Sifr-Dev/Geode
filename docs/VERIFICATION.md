# Verification

Run from a checkout with JDK 25 or newer and Maven 3.10 or newer:

```sh
mvn --batch-mode clean verify
```

On my machine (OpenJDK 25.0.5.1 and 27.0.1.1, Maven 3.10.0, Linux x86-64) both
JDKs report `BUILD SUCCESS`, 21 tests, 0 failures, 0 errors, 0 skipped: 3
format, 1 randomized model, 12 engine and 5 WAL fault-injection tests. The
reactor also builds the JMH benchmark module.

The CLI smoke path was run against the packaged jar: `put greeting hello`, then
`get greeting` printed `hello`, `scan a z` printed
`6772656574696e67 68656c6c6f`, and `compact` preserved both entries.

## Where each claim is checked

| Capability | Code | Test |
|---|---|---|
| atomic batch WAL, CRC-32 framing | `Format.java` | `FormatTest.logRoundTripsBinaryMutations`, `FormatTest.segmentRejectsCorruption` |
| recovery at every cut point | `GeodeEngine.java` | `WalRecoveryFaultTest.everyTornAppendOverZeroTailReopensWithPriorBatchIntact`, `WalRecoveryFaultTest.interruptedBatchIsAtomicUnderBothTearShapes` |
| single writer, concurrent readers | `GeodeEngine.java` | `GeodeEngineTest.concurrentReadersObserveCompleteValues`, `GeodeEngineTest.secondProcessCannotAcquireStoreLease` |
| stable snapshots, copied inputs | `Snapshot.java` | `GeodeEngineTest.snapshotIsStableAndInputsAreOwned` |
| compaction and generation swap | `StorageState.java` | `GeodeEngineTest.compactionPreservesDataAcrossReopen`, `GeodeEngineTest.uncommittedGenerationCannotReplaceCommittedManifest` |
| manifest and generation safety | `StorageState.java` | `GeodeEngineTest.manifestRejectsSegmentFromAnotherGeneration`, `GeodeEngineTest.failedOpenReleasesStoreLease` |
| model check | `GeodeEngine.java` | `RandomizedModelTest.deterministicOperationModelMatchesReferenceMap` |
| CLI | `cli/Main.java` | CLI smoke run above |
