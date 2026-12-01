# Rules per language

The Standards reviewer and the implementer read this file to know which rules apply to the files of a diff. For each language present, they read two layers:

- the plugin's file, when the table gives one: general rules, valid for any project;
- the project's `docs/standards/<language>.md`: its additions, and its exceptions to the plugin's rules, written `Exclude: R<n>, because <reason>` (`Écarte : R<n>, parce que <raison>` in a project set up before 0.10).

A language without a plugin file only has the project's rules.

| Extensions | Language | Plugin file |
|---|---|---|
| `.rs` | rust | `rust.md` |
| `.ts`, `.tsx`, `.js`, `.jsx`, `.mjs`, `.cjs` | typescript | `typescript.md` |
| `.py` | python | `python.md` |
| `.php` | php | none |

The rules only cover judgments that no tool checks: nothing that `clippy`, `eslint` with its recommended configuration or `ruff` with its default rules already catch. Each rule has a stable number, a sentence, an example and its source.
