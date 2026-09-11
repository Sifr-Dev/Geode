# Changelog

All notable changes to Geode are recorded here. The format follows Keep a
Changelog, and the project uses semantic versioning.

## 0.1.1 - 2025-05-24

Release plumbing and documentation for the 0.1.0 engine. The storage format
and the public API are unchanged, so 0.1.1 is a drop-in replacement.

### Added

- A tag-driven release workflow (`v*`) that checks the tag against the project
  version, verifies the library, confirms the jar contains only
  `dev/sifr/geode/**`, and attaches `geode-<version>.jar` and `SHA256SUMS` to
  the GitHub Release.
- Distribution packaging for Debian, Fedora, openSUSE, Gentoo and Nix, each
  pinned to the published `v0.1.1` tag tarball.
- Deep Arabic editions of the architecture, format, verification, benchmark and
  limit documents alongside the English ones.
- Recovery evidence: the crash test and the torn-append fault test are
  documented, with the measured 42.7 ms recovery after a `SIGKILL` over 5,000
  entries.
- Benchmark evidence: JMH point-operation numbers and the end-to-end Geode
  versus SQLite workload matrix, with the machine and commands recorded so the
  run can be repeated.

### Changed

- Rewrote the README and the documentation set for release: architecture,
  on-disk format, verification, benchmarks, limits and contribution guidance.
- The measurement harness now builds only under the `benchmarks` profile, so the
  default reactor produces the library and nothing else.
- Test scratch stores live under the build directory instead of the platform
  temporary directory.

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
