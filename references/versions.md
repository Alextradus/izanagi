# Versions during a milestone

The version number tells a version the user has accepted from a version under test. The `version_file` key of `.izanagi/config.env` says which file carries the version.

- **Between two milestones**, only the patch goes up: each PR merged into the main branch outside a milestone moves 0.1.0, 0.1.1, 0.1.2, in its own diff. The minor version stays the one of the last accepted milestone. The slices of a milestone do not touch the version.
- **When the user accepts the milestone**, after their manual test: the next minor (0.2.0) goes up on the milestone branch, in one commit, before the merge. The `v0.2.0` tag then goes on the merge commit, and is pushed. The main branch receives no direct commit. The next milestone starts again at 0.2.1.
- **One patch per branch, checked again before the merge.** A branch outside a milestone bumps the patch once: if its version is already ahead of the main branch, do not bump it again. Just before merging, read the version of the up-to-date main branch again. If another PR took that patch in the meantime, merge the main branch into yours, bump to the next patch, regenerate the lock file and push.
- **Never a number written in advance.** A plan says "the patch after the one on the main branch at the time of the PR", not "0.3.1": other sessions merge in parallel. Read the version on the up-to-date main branch just before bumping the patch.
- **Lock file.** If the stack has one that copies the version (`Cargo.lock`, `package-lock.json`, `uv.lock`), regenerate it and commit it with the version change.
- **Release.** Each `vX.Y.Z` tag gives a release, which `release.yml` builds when the tag is pushed. The merge commit already carries the version and the `## [X.Y.Z]` section of `CHANGELOG.md`, committed before the merge, because `release.yml` fails without them. A patch outside a milestone has a tag only if `izanagi:fix` publishes it, with the user's agreement. A patch from `izanagi:task` never has a tag.
- **1.0.0** marks the first public version. Set it only when the user asks.
