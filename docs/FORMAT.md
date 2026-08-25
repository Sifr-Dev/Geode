# Storage format version 1

English | [العربية](ar/FORMAT.md)

All integers are unsigned little-endian unless stated otherwise. Lengths are
checked against the remaining bytes before any allocation.

## WAL

`GEOWAL1\n` magic, followed by frames:

```text
u32 payloadLength      4 + mutation bytes
u32 mutationCount
mutation*              u8 type (1 put, 2 delete), u32 keyLength, key,
                       and for put u32 valueLength, value
u32 crc32              of the payloadLength field and the payload
```

One frame is one atomic batch. Frames replay in order.

The file is preallocated in 1 MiB windows. The region between the last written
frame and the physical end of the file is zero filler, and a frame header whose
length field is zero terminates recovery. The logical end of the log is the
offset of that zero length field, not the file size.

Because the file is preallocated, a crash that interrupts an append leaves the
unfinished frame surrounded by durable filler, so the position of the frame in
the file cannot decide whether it is recoverable. Recovery classifies each
frame by how much of it was written:

| Frame state | Result |
|---|---|
| Valid checksum | Replayed |
| Invalid, not fully covered by written bytes | Interrupted append, replay stops |
| Invalid, fully inside written bytes | Damaged data, open fails |
| Checksum cut mid-field, written prefix matches the recomputed checksum | Interrupted append, replay stops |

The offset of the first byte after the last non-zero byte is the written end.
Bytes past it are filler. A frame that fails validation inside written data is
fatal because discarding it would lose an acknowledged batch without a signal.

The tests that pin this behaviour enumerate every cut offset of an append in
both tear shapes: physical truncation and a cut over the zero tail. See
`WalRecoveryFaultTest`.

## Segment

`GEOSEG1\n`, `u64 count`, then for each entry `u32 keyLength`, `u32
valueLength`, key, value. A final `u32 CRC-32` covers every byte after the
magic. Entries are strictly unique and ordered by unsigned key bytes.

## Manifest

`GEOMAN1\n`, `u64 sequence`, `u64 generation`, `u64 segmentChecksum`, and a
`u32 CRC-32` over the three numeric fields. The manifest selects
`segment-G.sst` and `wal-G.log`, where `G` is its generation.

`sequence` is the number of mutations applied when the checkpoint was written.
It is stored for diagnostics and ordering; recovery replays the WAL after the
segment and does not need it to reconstruct state.

The segment is written and forced under the temporary name `segment.tmp`, the
new log under `wal.tmp`, and the new manifest under `MANIFEST.tmp`. The
generation-scoped files are moved into place, then `MANIFEST.tmp` is moved over
`MANIFEST` in one atomic rename, then the directory is forced. One manifest
replacement therefore selects one complete generation. A segment or log left by
a generation the manifest does not name is ignored.

The committed segment's CRC-32 identity is checked against the manifest at
open. A mismatch fails the open with
`segment identity does not match committed manifest`. Old generation files are
retained; see [LIMITS.md](LIMITS.md).

Version 1 readers reject any other magic and any malformed length. There is no
automatic migration.
