# Domain: supply-chain

## When it applies

Every project: it has dependencies, and its CI builds and publishes it. Read the dependency manifests and lock files, `.github/workflows/`, the release and update path, and anything run at install time.

## Classes

- `dependency-confusion` **Dependency source confusion.** A dependency resolves from a registry, a scope or a name the project did not mean, so a third party can publish what the build installs.
- `mutable-build-input` **Mutable build input.** The build fetches a script, an image, an action or a dependency by a tag, a branch or a URL that can change, without a pinned hash or lock entry.
- `install-time-code` **Code run at install time.** A dependency or the package itself runs a script on install (`postinstall`, a `build.rs` that downloads), and nothing restricts what it reaches.
- `fork-code-privileged` **Fork code in a privileged workflow.** A workflow triggered by `pull_request_target`, `workflow_run` or a comment checks out and runs code from a fork while it holds secrets or a write token.
- `workflow-expression-injection` **Workflow expression injection.** A title, a branch name or a comment enters a `run:` step through `${{ }}`, or reaches `GITHUB_ENV` or `GITHUB_OUTPUT`, and runs as a command.
- `ci-cache-poisoning` **Cache or artifact shared across trust levels.** A cache, an artifact or a workspace written by an untrusted job is read by a job that publishes or deploys.
- `automation-token-overreach` **Automation token overreach.** A workflow or a bot token has more permissions than its job uses, such as `contents: write` on a job that only reads.
- `unsigned-release` **Unverified release or update.** A release, an update or a downloaded binary is installed or published without checking its signature or hash against a trusted key.
- `plugin-trust-expansion` **Plugin or extension trust expansion.** A plugin, an extension or a hook gets the host's full authority, or a new version gains rights without the user approving them.
