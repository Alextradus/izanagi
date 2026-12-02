    echo "-- {{component}}: integration"
    # With IZANAGI_COVERAGE=1: measurement added to .coverage, as for the unit layer.
    if [[ ${IZANAGI_COVERAGE:-} == 1 ]]; then
      uv run --with pytest-cov==7.1.0 pytest tests/integration --cov --cov-append --cov-report=
    else
      uv run pytest tests/integration
    fi
