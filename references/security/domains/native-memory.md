# Domain: native-memory

## When it applies

The project has C or C++ code, Rust `unsafe` blocks, FFI bindings, or parsers of binary formats written by hand. Safe Rust, TypeScript and Python code outside these places has no finding here.

## Classes

- `out-of-bounds` **Out-of-bounds read or write.** An index, a length or an offset from the input reaches a buffer access without a bound check.
- `integer-overflow` **Integer overflow or truncation.** A size computed from the input overflows, wraps or loses bits before it sizes an allocation or a copy.
- `use-after-free` **Use after free or double free.** A pointer, a slice or a view outlives the memory it points to, or the memory is freed twice.
- `uninitialized-memory` **Uninitialized memory read.** A buffer or a struct is read, or sent out, before every byte of it is written.
- `unsafe-invariant` **Broken `unsafe` invariant.** An `unsafe` block or an FFI call relies on a length, an alignment, a lifetime or a thread rule that its callers do not enforce.
- `data-race` **Data race on shared state.** Two threads read and write the same memory without synchronization, or a check and its use race (TOCTOU).
- `library-search-path` **Library loaded from a writable path.** A plugin, a shared library or an executable is loaded by a name the search order can resolve from a folder a user can write.
