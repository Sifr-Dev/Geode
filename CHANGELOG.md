# Changelog

All notable changes to Geode are recorded here. The format follows Keep a
Changelog, and the project uses semantic versioning.

## 0.1.0 - 2025-05-09

First release.

### Added

- Embedded ordered byte-key/value store for Java 25 and newer, with an
  in-memory sorted state and one directory on disk.
- Atomic batch write-ahead log with CRC-32 framing and a preallocated zero
  tail.
- Recovery that replays complete batches, discards an interrupted append, and
  treats damage inside written data as fatal.
- Single-writer coordination through a writer lock and an exclusive file lease
  on the store directory.
- Stable snapshots, bounded scans with detached entries, and copy-on-write
  publication to readers.
- Explicit and automatic compaction into a checksummed sorted segment, with the
  generation committed by one atomic manifest replacement and a directory
  force.
- `SYNC` and `FLUSH_ONLY` durability modes.
- Command line client with `put`, `get`, `delete`, `scan` and `compact`.
- JMH engine benchmarks and an end-to-end workload runner with a SQLite
  comparator.
- Architecture, format, verification, benchmark and limit documentation in
  English and Arabic.

### Fixed

- A batch with an invalid mutation is rejected before any of its valid
  mutations is applied.
- A batch that would exceed the live-byte limit is rejected without changing
  the store or leaving it unusable.
- An interrupted append over the preallocated log tail is discarded instead of
  being reported as interior corruption.
- A failed open releases the store lease.
- Test scratch stores are created under the build directory instead of the
  platform temporary directory.

### Removed

- The unused `GeodeOptions.verifyOnOpen` option. CRC-32 verification on open is
  unconditional.
