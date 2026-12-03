# Test harness

The verification contract of this project. The `check-contract.sh` script of the Izanagi plugin, run by `/izanagi:init`, compares this file with `scripts/check.sh`, the CI and `scripts/dev.sh`.

- **Type**: {{type}}.
- **Target systems**: {{systems}}.
- **Manual test**: `{{manual_test}}`.
- **Deployment**: {{deployment_line}}
- **Security domains**: {{security_domains}}.

## Components

{{components_table}}

{{component_lines}}

## Test layers

`scripts/check.sh` runs the unit and integration layers of each component. `scripts/check.sh --full` also runs the functional layers, then the project's functional entry.

{{layers_table}}

{{layer_lines}}
