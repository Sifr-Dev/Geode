# Limits

English | [العربية](ar/LIMITS.md)

Geode is small on purpose. This page is the operating envelope, with numbers
from the code and from measurements on the reference machine.

## Hard limits

| Limit | Default | Notes |
|---|---:|---|
| Live data | 16 MiB | Sum of live key and value bytes; configurable up to available heap |
| Key size | 4,096 bytes | Configurable; keys must be non-empty |
| Value size | 4 MiB | Configurable |
| Batch frame | 8 MiB + 128 bytes | One `write` call must fit in one frame |
| Log segment trigger | 64 MiB | Automatic compaction after a write that reaches this offset |
| Concurrent writers | 1 | Enforced by a lock and a file lease |
| Open stores per directory | 1 per process | A second open fails |
| Format versions | 1 | Older or newer magic is rejected |

## Memory

The entire live data set is held in a sorted map in heap. `maxLiveBytes` counts
key and value bytes; the map structure, `byte[]` headers, `ByteKey` objects and
array copies add overhead on top, so heap use is several times the configured
figure. Size the heap for the map, not just for the payload.

Two operations briefly increase memory:

- the first write after a snapshot or scan copies the map structure (not the
  value arrays);
- compaction builds a sorted copy of the map before writing it.

## Disk

Every open checkpoints the recovered state and every compaction writes a new
generation. Old generation files are not deleted. Each generation leaves one
complete segment plus a 1 MiB preallocated WAL. A store holding a single entry
occupied 6.29 MB after six command line invocations, because each invocation
opened the store and created a generation.

The consequences:

- a long running service that compacts often grows disk without bound;
- the command line client adds a generation per command;
- disk headroom must cover the live segment plus the retained history.

Reclaiming old generations means removing files while the store is closed,
keeping only the segment and log whose generation number matches the binary
`MANIFEST`. Deleting the committed generation loses data.

Staging files (`segment.tmp`, `wal.tmp`, `MANIFEST.tmp`) can remain after a
crash. The next checkpoint deletes them before writing new ones. Files of a
generation that was never committed are ignored on open and are not removed
automatically.

## Write cost

`SYNC` costs one device flush per batch, measured at about 810 µs on this
machine. That is the floor for a single acknowledged write and the only way to
raise throughput is to batch. `FLUSH_ONLY` removes the flush and acknowledges
operating system buffered writes.

Writes are serialized. `get` takes the same writer lock, so a long compaction
delays point reads as well as writes. Scans and snapshots already open are not
delayed, because they iterate a published map.

## Durability boundaries

The `SYNC` promise is bounded by the storage stack:

- the filesystem must honour `fdatasync`, atomic rename and directory force;
- the device must honour its cache flush;
- the directory must be on a local filesystem, not a network filesystem with
  weaker rename semantics;
- a disk that loses a forced write breaks the guarantee.

`FLUSH_ONLY` acknowledges writes that are in the page cache. A process kill
keeps them; power loss can drop them.

Geode does not use checksums to defend against tampering. CRC-32 detects
accidental corruption. A writer with file access can rewrite data and
checksums.

## Scope

Geode is:

- a library that runs in one process;
- a sorted byte-key map with atomic batches, snapshots, bounded scans and
  explicit compaction;
- single writer, one directory, one process.

Geode is not:

- a server, and it has no wire protocol;
- replicated, and it has no consensus or failover;
- a SQL database, and it has no tables, query planner, joins or secondary
  indexes;
- multi-writer, and it has no cross-process coordination beyond the lease;
- transactional beyond one `write` batch, and it has no begin, commit or
  rollback across calls;
- encrypted or authenticated;
- a replacement for RocksDB or SQLite on data sets larger than memory, because
  it keeps everything in heap and rewrites everything on compaction.

## Operational limits

- Keys are compared as unsigned bytes. `0x80` sorts after `0x7f`.
- Empty keys are rejected; there is no way to represent one.
- A scan needs a non-empty lower bound, a non-empty upper bound, a lower bound
  before the upper bound, and a non-negative limit.
- Values are copied on read and on write. Large values cost large copies.
- The command line scan stops at 1,000 entries.
- A failed append or checkpoint puts the store into a failed state; reopen to
  recover the durable state.
- A corrupt committed segment fails the open. There is no repair mode; restore
  the directory from a backup.
- There is no automatic format migration. A future format version will reject
  version 1 files unless a documented migration exists.
