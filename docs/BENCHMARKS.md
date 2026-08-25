# Benchmarks

English | [العربية](ar/BENCHMARKS.md)

These are measured numbers from one machine, not product promises. The machine
and the exact commands are recorded below so the run can be repeated.

## Environment

| Item | Value |
|---|---|
| CPU | AMD Ryzen 7 7435HS, 8 cores, 16 threads |
| Memory | 15 GiB |
| Storage | `/dev/mapper/root`, XFS, no LUKS layer |
| Kernel | Linux 7.3.6-zen1-1-zen |
| JDK | OpenJDK 27.0.1.1 (build 27.0.1.1) |
| Maven | 3.10.0 |
| Data set | 20,000 entries, 8-byte keys, 128-byte values |
| Build | `dev.sifr:geode:0.1.0`, jar SHA-256 `50ab8c1a565de3342ad2a330b6975602704f627940de4dfb8beaede7ee939597` |

The machine was also running unrelated work during the runs. JMH reports an
error term; the end-to-end numbers are single samples. Treat the shape of the
results as the finding, not the last digit.

## Reproduce

```sh
WORK=/home/sifr/Workspaces/negative-build/geode-bench
mvn -q -Pbenchmarks -DskipTests package
java -Djava.io.tmpdir=$WORK/tmp -jar benchmarks/target/geode-benchmarks-0.1.0.jar \
  -f 2 -wi 3 -i 5 -w 1s -r 1s -p entries=10000 -rf text
JAVA_TOOL_OPTIONS=-Djava.io.tmpdir=$WORK/tmp \
  bash bench/workload-matrix.sh $WORK/matrix 20000 20000 4000
```

`-Djava.io.tmpdir` points at the XFS volume: the SQLite JDBC driver extracts a
native library into that directory, and the default temporary directory on this
host is memory-backed. JMH parameters: two forks, three 1-second warmup
iterations, five 1-second measurement iterations, average time per operation.
The workload matrix uses 20,000 read samples and 4,000 write samples.

SQLite runs through the same adapter with the same call sequence, key and value
sizes, and random order. Durability classes line up as follows:

| Geode | SQLite |
|---|---|
| `FLUSH_ONLY` | WAL journal, `synchronous=NORMAL` |
| `SYNC` | WAL journal, `synchronous=FULL` |

## Point operations and batches

JMH, 10,000 entries, average time per operation. Lower is better.

| Benchmark | `FLUSH_ONLY` | `SYNC` |
|---|---:|---:|
| `getExisting` | 0.087 ± 0.001 µs | 0.086 ± 0.001 µs |
| `getMissing` | 0.087 ± 0.008 µs | 0.087 ± 0.004 µs |
| `putSmall`, 1 mutation | 1.951 ± 0.065 µs | 815.407 ± 3.794 µs |
| `writeBatch`, 100 mutations | 54.532 ± 4.818 µs | 1444.405 ± 32.511 µs |
| `scanHundred`, 100 entries | 2.499 ± 0.065 µs | 2.493 ± 0.072 µs |

The `SYNC` cost is the device flush. A single acknowledged write costs about
810 µs, and a 100-mutation batch costs about 1.44 ms, so one flush amortises
over the batch.

## End-to-end workloads

`bench/workload-matrix.sh`, 20,000 entries, 128-byte values. Throughput in
operations per second; `p50` and `p99` in microseconds per operation.

### `FLUSH_ONLY`

| Workload | Geode ops/s | Geode p50 | Geode p99 | SQLite ops/s | SQLite p50 | SQLite p99 |
|---|---:|---:|---:|---:|---:|---:|
| fill (20,000 puts) | 220,295 | 4.5 | 4.5 | 49,015 | 20.4 | 20.4 |
| sequential read | 2,905,058 | 0.21 | 0.83 | 220,376 | 3.86 | 8.77 |
| random read | 1,405,514 | 0.56 | 1.76 | 175,711 | 5.13 | 13.33 |
| scan 100 | 109,174 | 6.56 | 37.0 | 34,761 | 27.9 | 46.5 |
| scan 1,000 | 16,228 | 46.6 | 314 | 5,970 | 165 | 243 |
| sequential overwrite | 368,620 | 2.29 | 5.15 | 63,479 | 13.3 | 25.6 |
| random overwrite | 314,565 | 2.85 | 6.87 | 58,350 | 15.7 | 35.9 |
| mixed read/write | 471,621 | 2.38 | 7.07 | 70,305 | 13.8 | 33.6 |
| batch write, 100 rows | 10,398 batches/s | 66.6 | 223 | 4,157 batches/s | 165 | 363 |
| compact (once) | 38.5 | 25,962 | 25,962 | 78.4 | 12,747 | 12,747 |

### `SYNC`

| Workload | Geode ops/s | Geode p50 | Geode p99 | SQLite ops/s | SQLite p50 | SQLite p99 |
|---|---:|---:|---:|---:|---:|---:|
| fill (20,000 puts) | 1,226 | 815.7 | 815.7 | 770 | 1,299 | 1,299 |
| sequential read | 2,100,211 | 0.22 | 1.00 | 222,933 | 3.89 | 8.40 |
| random read | 1,781,070 | 0.44 | 1.44 | 179,282 | 5.07 | 11.8 |
| scan 100 | 129,162 | 5.63 | 28.5 | 34,266 | 27.2 | 74.9 |
| scan 1,000 | 21,769 | 34.0 | 215 | 5,812 | 170 | 246 |
| sequential overwrite | 1,233 | 779 | 1,495 | 790 | 1,230 | 2,002 |
| random overwrite | 1,225 | 781 | 1,515 | 774 | 1,241 | 3,144 |
| mixed read/write | 2,462 | 522 | 1,465 | 1,532 | 1,076 | 2,045 |
| batch write, 100 rows | 708 batches/s | 1,339 | 2,157 | 671 batches/s | 1,403 | 2,317 |
| compact (once) | 43.2 | 23,164 | 23,164 | 55.7 | 17,957 | 17,957 |

`fill`, `compact` and the batch rows have one sample per operation group, so
their p50 and p99 equal the mean.

Read comparisons need one caveat. Geode answers point reads from its in-heap
map, while SQLite answers through JDBC and its page cache. The read ratio
includes the JDBC boundary, and it says as much about where the data lives as
about index efficiency. Write ratios are the interesting part: in `FLUSH_ONLY`
Geode is 5 to 6 times faster on single writes, and in `SYNC` both engines sit
at the same device-flush floor, with Geode ahead by roughly 50 percent.

## Compaction

One explicit compaction of 20,000 live entries:

| Mode | Geode | SQLite `VACUUM` |
|---|---:|---:|
| `FLUSH_ONLY` | 25.9 ms | 12.7 ms |
| `SYNC` | 23.2 ms | 18.0 ms |

Geode is slower because it writes the complete sorted state, forces it, and
forces the new log and the directory. SQLite `VACUUM` rewrites its file with
its own batching. Repeated compaction is not a free operation in either engine,
and in Geode it also grows the directory; see [LIMITS.md](LIMITS.md).

## Recovery

`RecoveryRunner` measures a cold open.

| Test | Result |
|---|---|
| reopen and read 20,000 entries (`SYNC`) | 94.3 ms total, 4.72 µs per entry |
| 5,000 entries, 200 acknowledged writes, `SIGKILL`, reopen and verify | 42.7 ms, 0 acknowledged writes lost |
| directory size after the crash test | 4,591,048 bytes |

Recovery includes reading and checking the committed segment, replaying the
log, and checkpointing a fresh generation. The log in this test holds only the
final writes, so the measurement is mostly segment reading and checkpointing.

## Reading the numbers

- Single-write throughput in `SYNC` is the device's `fdatasync` rate. Geode does
  one flush per batch, so batching is the only way to raise it.
- Point reads do not touch the disk after open. The entire live set is in
  memory, which is the design and also its main limit.
- Scans copy every returned entry. A 1,000-entry scan moves 1,000 keys and 1,000
  values through `Entry`, which is why it costs tens of microseconds.
- SQLite is a capable comparator, not a target. It stores data on disk, handles
  concurrent connections and survives data sets far larger than memory. Geode
  does none of those things.
