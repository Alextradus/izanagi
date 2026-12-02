    echo "-- {{component}}: unit"
    # With IZANAGI_COVERAGE=1, pytest-cov adds each layer's measurement to the
    # .coverage file (`--cov-append`), without a report (`--cov-report=`):
    # `coverage report` summarizes it at the end. pytest-cov facts, read on 2026-11-19:
    # https://pytest-cov.readthedocs.io/en/latest/config.html
    if [[ ${IZANAGI_COVERAGE:-} == 1 ]]; then
      uv run --with pytest-cov==7.1.0 pytest tests/unit --cov --cov-append --cov-report=
    else
      uv run pytest tests/unit
    fi
