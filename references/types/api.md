# Type: api

An API or network service, without a graphical interface.

## Test layers

- Unit: the business logic, without network or database (`cargo test`, `vitest`, `pytest`).
- Integration: the routes, through a real HTTP request against the service started on a local port, with a test database the test starts itself (`reqwest` in Rust, `supertest` with vitest, `httpx` with pytest).
- Functional: an end-to-end HTTP scenario against the running service, without access to its code. A fixture starts the service on a free port and stops it at the end (`reqwest` in `tests/fonctionnel_*.rs`, `fetch` with vitest, `httpx` with pytest).

## Default manual test

Start the service (`npm run dev`, `uv run fastapi dev`, `cargo run`), then call a route with `curl` from a second terminal.

## CODING_STANDARDS.md sections

- **Unvalidated input.** A route accepts a body or a parameter without a type or size check.
- **Broken contract.** A response field changes name or type without clients being told.
- **Migration that cannot be replayed.** A schema change fails on an already migrated database, or loses data.
- **Secret in the repository.** A key or a password is written in the code or in a tracked file.

## Security

Vulnerability classes the security reviewer looks for in the diff, at the high risk level.

- **Injection.** Request input enters an SQL query, a system command or a file path without a bound parameter or validation.
- **Missing access control.** A route reads or changes a resource without checking that the caller is allowed to, or trusts an identifier the client provides.
- **Weakened authentication.** A token is not verified (signature, expiry, audience), or a password is stored without a slow hash.
- **Leak in responses or logs.** An error returns an internal trace, or a log writes a token, a password or personal data.
- **Request to a supplied address.** The service calls a URL the client gives without an allow list of hosts.
- **Secret in the repository.** A key or a password is written in the code or in a tracked file.

## Deliverable

The release attaches no file. The tag and the release mark the version, and `deploiement.yml` puts that version into service.

## Deployment

Izanagi does not choose a host. The project writes the command that deploys a tag, in the `deployment` entry of `docs/agents/harness.md`, and `deploiement.yml` runs it by hand on a tag. As long as it is "à préciser", the workflow does not exist.

The command reads repository secrets, for example the host's token or the production database connection string. GitHub does not put them in its environment. The command therefore writes them as `${{ secrets.NAME }}` expressions, for example `FLY_API_TOKEN=${{ secrets.FLY_API_TOKEN }} flyctl deploy`. The `wizard` skill helps set these secrets in the repository settings.

## Prerequisites

The stack's toolchain, and the test database (local service, container or SQLite). Add the port used to the project's documentation.
