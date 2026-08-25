package dev.sifr.geode;

import java.util.NavigableMap;

/**
 * An immutable point-in-time view of the sorted state. Construction takes
 * ownership of a map that the caller copied under the writer lock.
 */
final class StorageState {
    final NavigableMap<ByteKey, byte[]> values;
    final long sequence;

    StorageState(NavigableMap<ByteKey, byte[]> owned, long sequence) {
        this.values = java.util.Collections.unmodifiableNavigableMap(owned);
        this.sequence = sequence;
    }
}
