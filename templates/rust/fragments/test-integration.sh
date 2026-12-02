    echo "-- {{component}}: integration"
    # Cargo facts, read on 2026-11-19:
    # - `--test` accepts a glob pattern between quotes.
    #   https://doc.rust-lang.org/cargo/commands/cargo-test.html
    # - A target missing a feature of its `required-features` is skipped
    #   silently when nothing names it, but a target selected by `--test`, name or
    #   pattern, fails the command ("requires the features").
    #   https://doc.rust-lang.org/cargo/reference/cargo-targets.html and
    #   unit_generator.rs of https://github.com/rust-lang/cargo, tried with cargo 1.99.
    # The `'*'` pattern would take the `functional_*` tests and fail without the
    # `functional` feature. The step therefore names each test of `tests/` read in
    # `cargo metadata`, except `functional_*` and the tests that declare
    # `required-features`: those stay skipped, as without `--test`. One target
    # per line by cutting before each `{"kind":`. Without any test, the step
    # fails.
    metadata="$(cargo metadata --no-deps --format-version 1 --locked)"
    start='{"kind":'
    newline=$'\n'
    target_name='^\{"kind":\["test"\],[^}]*"name":"([^"]*)"'
    with_features='"required-features":\["'
    integration_tests=()
    while IFS= read -r target; do
      [[ $target =~ $with_features ]] && continue
      [[ $target =~ $target_name ]] || continue
      name="${BASH_REMATCH[1]}"
      [[ $name == functional_* || " ${integration_tests[*]-} " == *" $name "* ]] || integration_tests+=(--test "$name")
    done <<<"${metadata//"$start"/"$newline$start"}"
    if [[ ${#integration_tests[@]} -eq 0 ]]; then
      echo "check.sh: {{component}}: no integration test in tests/" >&2
      exit 1
    fi
    # With IZANAGI_COVERAGE=1: measurement kept for `cargo llvm-cov report`.
    if [[ ${IZANAGI_COVERAGE:-} == 1 ]]; then
      cargo llvm-cov --no-report --workspace --locked "${integration_tests[@]}"
    else
      cargo test --workspace --locked "${integration_tests[@]}"
    fi
