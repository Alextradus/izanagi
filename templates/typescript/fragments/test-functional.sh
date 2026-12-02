    echo "-- {{component}}: functional"
    # The `test:functional` script of package.json runs the Vitest project
    # `functional` or Playwright. Without coverage measurement: Playwright
    # writes no Vitest report.
    npm run test:functional
