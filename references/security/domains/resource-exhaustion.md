# Domain: resource-exhaustion

## When it applies

Untrusted input can make the project spend shared CPU, memory, disk, connections, workers, queues, or quota that someone pays for. Only a shared resource counts: a user who slows down their own request has no finding.

## Classes

- `superlinear-processing` **Superlinear processing.** A regular expression, a parser, a sort or a nested loop takes time that grows faster than the input, on input an outsider controls.
- `decompression-bomb` **Decompression or expansion bomb.** An archive, an image, a compressed body or an XML or YAML document expands far beyond its size, without a limit.
- `query-amplification` **Query amplification.** One request triggers a number of database or downstream calls that grows with a value the caller chooses.
- `unbounded-buffer` **Unbounded buffer or collection.** A body, an upload, a list, a map or a queue grows with the input, without a size or count limit.
- `resource-leak` **Resource leak on an error path.** A file handle, a connection, a temporary file or a lock is not released when a request fails or is cancelled.
- `pre-auth-work` **Expensive work before authentication.** An unauthenticated request triggers costly work (hashing, rendering, a remote call) before any check limits it.
- `quota-gap` **Quota not enforced on every path.** A rate limit or a quota is counted per instance, per route or per key that the caller can change, or resets in a way the caller controls.
- `paid-quota-spend` **Paid quota spent by an outsider.** An outsider can make the project spend a paid API, model tokens, SMS or emails without a per-user limit.
