    echo "-- {{component}}: unit"
    # Vitest fact, read on 2026-11-19: `test.projects` declares several named
    # projects in one configuration, and `--project <name>` runs only one.
    # https://vitest.dev/guide/projects
    # The `test:unit` script of package.json runs the `unit` project.
    # With IZANAGI_COVERAGE=1, the measurement goes into a blob report, which
    # `vitest run --merge-reports --coverage` merges at the end. Vitest facts,
    # read on 2026-11-19: `--coverage` turns measurement on
    # (https://vitest.dev/guide/coverage), `--outputFile.blob` chooses the
    # blob report's file (https://vitest.dev/guide/reporters), and the blob
    # keeps coverage since Vitest 2 (https://github.com/vitest-dev/vitest/pull/5736).
    # The folder is in node_modules, which `npm ci` empties on each run.
    if [[ ${IZANAGI_COVERAGE:-} == 1 ]]; then
      npm run test:unit -- --coverage --coverage.reportsDirectory=node_modules/.izanagi-coverage/unit --reporter=default --reporter=blob --outputFile.blob=node_modules/.izanagi-coverage/blob/unit.json
    else
      npm run test:unit
    fi
