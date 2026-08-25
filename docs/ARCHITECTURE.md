# Architecture

English | [العربية](ar/ARCHITECTURE.md)

Geode keeps a sorted map in memory, a preallocated write-ahead log on disk, and a
manifest that names exactly one committed generation. Every operation either
extends the log or replaces the manifest. Nothing else is state.

## Process model

A store is one directory. Opening it creates a `LOCK` file and takes an
exclusive `FileLock` on it for the lifetime of the store. A second process that
opens the same directory receives
`database is already opened by another process`; a second open inside the same
JVM receives `database is already opened in this process`. The lease is
coordination, not security: it keeps two writers from interleaving frames, and
it is released on `close` and on a failed open.

Writers are serialized by a `ReentrantLock`. `put`, `delete`, `write`, `compact`
and `get` all take that lock. Snapshots and scans do not: they take an
immutable reference to the published map and iterate it outside the lock. Reads
are therefore thread safe, but two point reads serialize with each other and
with an in-progress write.

`GeodeOptions` fixes the limits at open time. No system property changes the
storage semantics.

## Files

| File | Role |
|---|---|
| `LOCK` | File lock that bounds the store to one process |
| `MANIFEST` | Committed generation, checkpoint sequence, segment checksum |
| `segment-G.sst` | Complete sorted state for generation `G` |
| `wal-G.log` | Frames appended after the checkpoint of generation `G` |
| `segment.tmp`, `wal.tmp`, `MANIFEST.tmp` | Checkpoint staging files |

Generation numbers only increase. A checkpoint writes generation `G + 1` and
replaces `MANIFEST`; the files of `G` stay on disk.

## Write path

`put` and `delete` are a one-mutation `write`. A batch goes through five steps
under the writer lock:

1. **Validate.** Copy each mutation, then check that the key is non-empty and
   within `maxKeyBytes`, and the value within `maxValueBytes`. A batch with any
   invalid mutation is rejected before anything is applied.
2. **Size.** Track, per touched key, the value before the batch and the value
   after it, then compute the live-byte total the store would hold. If it would
   exceed `maxLiveBytes`, the call throws `IOException` and the store is
   unchanged and stays usable.
3. **Apply.** If a reader view is live, copy the map once. Apply every mutation
   in iteration order. The `sequence` counter advances once per mutation.
4. **Append.** Encode the whole batch as one frame and append it at the logical
   end of the log.
5. **Force.** In `SYNC`, call `FileChannel.force(false)` before returning. In
   `FLUSH_ONLY`, return once the bytes are in the operating system's page cache.

Step 4 or 5 failing puts the store into a failed state. `get`, `put`, `delete`,
`write` and `compact` then throw `database entered failed state; reopen to
recover` until the store is reopened. The in-memory map has advanced at that
point, so continuing to serve it would expose data that is not durable.

## The log

```
GEOWAL1\n
frame*
```

A frame is a length-prefixed batch:

```
u32 payloadLength      4 + mutations
u32 mutationCount
mutation*              u8 type, u32 keyLength, key, [u32 valueLength, value]
u32 crc32              of payloadLength and payload
```

All integers little-endian. One frame is one atomic batch. The encoded payload
is capped at 8 MiB + 128 bytes.

The log is preallocated in 1 MiB windows. The bytes between the end of the last
frame and the end of the file are zeros, and a zero length field terminates
recovery. The logical end of the log is therefore the offset of the first zero
length field, not the file size. Appending inside the reserved window keeps
filesystem allocation work out of the fsync path.

The end-of-file marker and the crash contract interact. A write cut short
leaves part of a frame followed by filler, so "last frame in the file" cannot
decide whether the frame is recoverable. Recovery uses how much of the frame
was written:

- a frame that validates is replayed, including one whose final byte is zero;
- a frame that does not validate and is not fully covered by written bytes is
  an interrupted append and ends replay;
- a frame that does not validate inside written bytes is damaged and makes the
  open fail;
- checksum bytes may be cut mid-field; the cut is accepted only when the
  written prefix matches the recomputed checksum and the rest is filler.

The rule exists to keep two bad outcomes apart: replaying a batch that was never
acknowledged, and dropping a batch that was acknowledged and later damaged.

## Publication and readers

The live map is a `TreeMap<ByteKey, byte[]>`. `ByteKey` compares with
`Arrays.compareUnsigned`, so ordering is unsigned lexicographic over the raw
key bytes. Values are byte arrays owned by the map.

`snapshot()` and `scan()` publish the current map as an unmodifiable
`NavigableMap` together with its sequence, and set a `shared` flag. The next
write copies the map once before mutating and clears the flag. This gives three
properties:

- a snapshot is a fixed point in time; later writes cannot change it;
- opening many scans with no write in between does not copy the map;
- a write after a scan pays one copy, not one per mutation.

`get` clones the stored array before returning, `Entry` clones on construction
and on access, and `Mutation` clones at the public boundary. No caller can hold
or mutate an internal array.

`scan(from, to, limit)` walks `[from, to)` with a non-negative limit and rejects
an empty bound or a lower bound that is not before the upper bound. Iteration
holds no lock, so a scan sees exactly the state that was published when it was
created.

## Recovery

`Geode.open` runs the same sequence every time:

1. Create the directory if needed and take the `LOCK` lease.
2. Read `MANIFEST` if it exists. It gives generation `G`, the checkpoint
   sequence, and the CRC-32 of `segment-G.sst`.
3. Read and validate `segment-G.sst`. Its trailing checksum must equal the
   manifest value, otherwise the open fails with
   `segment identity does not match committed manifest`.
4. Read `wal-G.log`, validate each frame, apply complete frames in order, and
   check every replayed mutation against the current limits.
5. Checkpoint the recovered state immediately: write generation `G + 1`, a new
   manifest and a new preallocated log, then force the directory.

Step 5 is why recovery is idempotent. A store never appends after a damaged or
partial tail, and a log is never replayed twice: the checkpoint after recovery
moves the manifest past everything that was replayed. Files from a generation
that was never committed are ignored because the manifest still names the old
one.

## Compaction

`compact()` and the automatic compaction in the write path call the same
routine:

1. Delete stale staging files.
2. Write the live map to `segment.tmp` and force it. The file ends with a CRC-32
   of all bytes after the magic.
3. Write `MANIFEST.tmp` with the checkpoint sequence, generation `G + 1`, and
   the new segment checksum. It carries its own CRC-32 over its numeric fields.
4. Write `wal.tmp` with the log magic, preallocate 1 MiB, and force it.
5. Atomically move `segment.tmp` to `segment-G+1.sst` and `wal.tmp` to
   `wal-G+1.log`.
6. Atomically replace `MANIFEST` with `MANIFEST.tmp`.
7. Force the directory, switch the active log channel, and keep the previous
   generation's files.

The manifest replacement in step 6 is the commit point. Before it, the old
manifest still selects the old generation and the new files are ignored. After
it, the new files were already forced. A crash between steps 5 and 6 leaves
extra files but no visible change. A crash during step 6 leaves one of the two
manifests, because the replacement is atomic. A filesystem that cannot rename
atomically fails the checkpoint with
`atomic checkpoint replacement is required but unsupported`; Geode does not fall
back to a non-atomic copy.

Compaction writes the whole live set and blocks writers while it runs.
Automatic compaction runs after a write when the log's logical end reaches
`maxSegmentBytes` (64 MiB by default).

## Durability

`SYNC` is the default and the only mode that promises survival of power loss.
The promise is bounded by `force(false)` reaching stable storage: the filesystem
must honour `fdatasync` and the device must honour its cache flush. A write
returns only after that call completes.

`FLUSH_ONLY` removes the force. An acknowledged batch is in the page cache, so
it survives a process kill but can be lost on power failure. It is for
rebuildable data and for bulk loads that are followed by `close` or `compact`.

`close` forces the active log and releases the lease. It does not checkpoint.

## Failure states

| Trigger | Effect |
|---|---|
| Invalid key, value or batch | `IllegalArgumentException`, store unchanged |
| Live-byte limit exceeded | `IOException`, store unchanged and usable |
| Log append or force fails | Failed state until reopen |
| Checkpoint fails | Failed state until reopen |
| Second process opens the directory | `IOException`, no state change |
| Corrupt segment or written WAL data | Open fails, files untouched |

A failed state is deliberate: it prevents a reader from observing memory that
the log does not contain.
