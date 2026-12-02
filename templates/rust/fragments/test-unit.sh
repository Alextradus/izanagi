    echo "-- {{component}}: unit"
    # Cargo facts, read on 2026-11-19:
    # - `--doc` combines with no other target option.
    #   https://doc.rust-lang.org/cargo/commands/cargo-test.html
    # - `--lib` and `--doc` exit with an error ("no library targets found") when
    #   no selected package has a library. Source: unit_generator.rs of
    #   https://github.com/rust-lang/cargo (src/ops/cargo_compile/), tried with cargo 1.99.
    # - In `cargo metadata`, `"doctest":true` marks a library whose doctests
    #   run: type lib, rlib or proc-macro, without `doctest = false`.
    #   Source: src/workspace/manifest.rs of the same repository.
    # The library is therefore looked up in `cargo metadata`, which covers the
    # whole workspace, even when the root is a virtual manifest. A library of any
    # type (cdylib and staticlib included) has `--lib` tests.
    metadata="$(cargo metadata --no-deps --format-version 1 --locked)"
    library='"kind":\[[^]]*"(lib|rlib|dylib|cdylib|staticlib|proc-macro)"'
    # With IZANAGI_COVERAGE=1, `cargo llvm-cov --no-report` replaces `cargo test`
    # and keeps its measurements until the `cargo llvm-cov report` at the end.
    # cargo-llvm-cov fact, read on 2026-11-19: `clean --workspace`, then several
    # `--no-report`, then `report` merges the measurements. The doctests need
    # Rust nightly (`--doctests`, unstable): they run without measurement.
    # https://github.com/taiki-e/cargo-llvm-cov
    if [[ $metadata =~ $library ]]; then
      unit_targets=(--lib --bins)
    else
      unit_targets=(--bins)
    fi
    if [[ ${IZANAGI_COVERAGE:-} == 1 ]]; then
      cargo llvm-cov --no-report --workspace --locked "${unit_targets[@]}"
    else
      cargo test --workspace --locked "${unit_targets[@]}"
    fi
    if [[ $metadata == *'"doctest":true'* ]]; then
      cargo test --workspace --locked --doc
    fi
