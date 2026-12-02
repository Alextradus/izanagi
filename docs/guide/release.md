# Release and delivery

[Guide](README.md) · [Getting started](getting-started.md) · [Flows](flows.md) · [Tests](tests.md) · [Guardrails](guardrails.md) · [Release](release.md)

The closing of a milestone writes the version's section into `CHANGELOG.md`, in the Keep a Changelog format, and has you reread it. It then sets the `vX.Y.Z` tag on the merge commit and only pushes it with your approval. A fix from `/izanagi:fix` does the same when you choose to publish it. `/izanagi:task` never publishes. Its change goes into the next version. The first release creates `CHANGELOG.md`. A migrated project does not get its past versions in it.

The `language` key of `.izanagi/config.env` sets the language of the changelog and of the release notes, as for everything the flows write into the project. `init` asks for it first, and it is `en` by default.

On the tag push, `.github/workflows/release.yml` checks that the tag equals the version of the version file, then `scripts/release-notes.sh` extracts the version's section from `CHANGELOG.md`. A wrong tag, or a version without a section, stops the workflow before anything is published. Otherwise, it builds the deliverable and creates the GitHub release with these notes. With several components, the version is read in the one the `version_component` key names, the first one by default.

The deliverable depends on the application type, according to its sheet in `references/types/`:

| Type | Deliverable |
|---|---|
| cli | Rust: one archive of the binaries per target system, attached to the release. TypeScript: the package on npm. Python: the package on PyPI. |
| library | the package on crates.io, npm or PyPI |
| api, web-frontend, plugin | no file, the tag and the release mark the version |
| data-ml, desktop, game, mobile | none by default, the project writes its own in the `deliverable` job of `release.yml` |

Publishing to a registry goes through trusted publishing, without a token stored as a secret. Only you can configure it, on the registry's side, before the first tag.

Izanagi does not choose a host. For an api or a web front end, `init` asks for the command that deploys a tag. The "Deployment" line of `docs/agents/harness.md` holds this command, or "to define". When it holds a command, the project gets `.github/workflows/deploy.yml`, which you start by hand on a tag (`gh workflow run deploy.yml -f tag=vX.Y.Z`). The workflow checks the form of the tag before the checkout, then runs the command as it is. To roll back, run the same workflow again with the previous tag. The secrets the command reads are secrets of the GitHub repository, which only you can set. GitHub does not put them in the command's environment, so it writes them as `${{ secrets.NAME }}` expressions, for example `FLY_API_TOKEN=${{ secrets.FLY_API_TOKEN }} flyctl deploy`.

`.github/pull_request_template.md` gives each pull request four headings: What, Why, Verification and Risk. The pull requests the flows open follow these headings.

`check-contract.sh` asks for `release.yml` in a project that has components, and for `deploy.yml` when the "Deployment" line holds a command. In both, it checks that each action is pinned by SHA and that each job declares its permissions.
