# Type: api

An API or network service, without a graphical interface.

## Test layers

- Unit: the business logic, without network or database (`cargo test`, `vitest`, `pytest`).
- Integration: the routes, through a real HTTP request against the service started on a local port, with a test database the test starts itself (`reqwest` in Rust, `supertest` with vitest, `httpx` with pytest).
- Functional: an end-to-end HTTP scenario against the running service, without access to its code. A fixture starts the service on a free port and stops it at the end (`reqwest` in `tests/functional_*.rs`, `fetch` with vitest, `httpx` with pytest).

## Default manual test

Start the service (`npm run dev`, `uv run fastapi dev`, `cargo run`), then call a route with `curl` from a second terminal.

## CODING_STANDARDS.md sections

- **Unvalidated input.** A route accepts a body or a parameter without a type or size check.
- **Broken contract.** A response field changes name or type without clients being told.
- **Migration that cannot be replayed.** A schema change fails on an already migrated database, or loses data.
- **Secret in the repository.** A key or a password is written in the code or in a tracked file.

## Security

Vulnerability classes that `reviewer-security` looks for in a diff at the high risk level, and that the security audit looks for in the whole project. Each class starts with its slug, which a finding copies into its `Class` line. The domain files of the `Domains:` line (`references/security/domains/`) add their classes, with the domains the project's `harness.md` declares.

- `sql-injection` **Query built from input.** Request input enters an SQL, NoSQL or search query by concatenation, without a bound parameter.
- `command-injection` **Command built from input.** An argument or the content of a file enters a shell command without escaping.
- `path-traversal` **Path outside the expected folder.** A path from the input contains `..` or an absolute path, and the code reads or writes outside the target folder.
- `missing-authorization` **Missing access control.** A route reads or changes a resource without checking that the caller may, or trusts an identifier the client provides.
- `mass-assignment` **Field the client should not set.** The request body sets a field the route meant to control (owner, role, price, state), because the handler copies it whole into the record.
- `weak-authentication` **Weakened authentication.** A password is stored without a slow hash, a secret is compared in non-constant time, or a route that should require a session does not.
- `log-leak` **Leak in responses or logs.** An error returns an internal trace, or a log writes a token, a password or personal data.
- `ssrf` **Request to a supplied address.** The service fetches a URL the client gives, through redirects too, without an allow list of hosts.
- `business-logic-bypass` **Business rule bypassed.** A step of a flow (payment, approval, quota) can be skipped, repeated or reordered by calling the routes in another order or concurrently.
- `secret-in-repo` **Secret in the repository.** A key or a password is written in the code or in a tracked file.

Domains: supply-chain, auth-sessions, data-isolation, resource-exhaustion

## Deliverable

The release attaches no file. The tag and the release mark the version, and `deploy.yml` puts that version into service.

## Deployment

Izanagi does not choose a host. The project writes the command that deploys a tag, in the `deployment` entry of `docs/agents/harness.md`, and `deploy.yml` runs it by hand on a tag. As long as it is "to define", the workflow does not exist.

The command reads repository secrets, for example the host's token or the production database connection string. GitHub does not put them in its environment. The command therefore writes them as `${{ secrets.NAME }}` expressions, for example `FLY_API_TOKEN=${{ secrets.FLY_API_TOKEN }} flyctl deploy`. The `wizard` skill helps set these secrets in the repository settings.

## Prerequisites

The stack's toolchain, and the test database (local service, container or SQLite). Add the port used to the project's documentation.
