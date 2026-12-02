    echo "-- {{component}}: functional"
    # Cargo facts, read on 2026-11-19:
    # - `--test` accepts a glob pattern between quotes. A pattern without a
    #   target fails the command: an empty layer does not pass.
    #   https://doc.rust-lang.org/cargo/commands/cargo-test.html
    # - With resolver 2 or later (editions 2021 and 2024), `--features` applies
    #   to all the packages selected by `--workspace`.
    #   https://doc.rust-lang.org/cargo/reference/features.html
    #   Tried with cargo 1.99: a workspace where a single package declares the
    #   `functional` feature passes.
    # With IZANAGI_COVERAGE=1: measurement kept for `cargo llvm-cov report`.
    # The cargo-llvm-cov page does not say whether `--test` accepts a pattern: the
    # pattern goes as it is to `cargo test`, to check on the first CI.
    if [[ ${IZANAGI_COVERAGE:-} == 1 ]]; then
      cargo llvm-cov --no-report --workspace --locked --features functional --test 'functional_*'
    else
      cargo test --workspace --locked --features functional --test 'functional_*'
    fi
