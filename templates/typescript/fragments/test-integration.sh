    echo "-- {{component}}: integration"
    # The `test:integration` script of package.json runs the Vitest project
    # `integration` (`--project`, see https://vitest.dev/guide/projects, read on 2026-11-19).
    # With IZANAGI_COVERAGE=1, the measurement goes into a blob report, as for
    # the unit layer.
    if [[ ${IZANAGI_COVERAGE:-} == 1 ]]; then
      npm run test:integration -- --coverage --coverage.reportsDirectory=node_modules/.izanagi-coverage/integration --reporter=default --reporter=blob --outputFile.blob=node_modules/.izanagi-coverage/blob/integration.json
    else
      npm run test:integration
    fi
