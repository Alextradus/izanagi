# Type: cli

A command-line tool.

## Test layers

- Unit: the logic, without input or output (`cargo test`, `vitest`, `pytest`).
- Integration: the modules with the real file system, in a temporary folder the test creates (`cargo test` in `tests/`, `vitest`, `pytest` with `tmp_path`).
- Functional: the binary run with arguments. The test checks the exit code, stdout and stderr (`assert_cmd` in Rust, `execa` with vitest, `subprocess` with pytest).

## Default manual test

Run the command on a real case, in a terminal, from the project folder (`cargo run -- <args>`, `npm run dev`, `uv run <command>`).

## CODING_STANDARDS.md sections

- **Wrong exit code.** An error exits with 0, or a success with a non-zero code.
- **Writing to the wrong stream.** An error message goes to stdout, or data to stderr, and breaks pipes.
- **Destruction without confirmation.** The command overwrites or deletes files without an explicit option.

## Security

Vulnerability classes the security reviewer looks for in the diff, at the high risk level.

- **Command built from input.** An argument or the content of a file enters a shell command without escaping.
- **Path outside the expected folder.** A path read from an archive or an input file contains `..` or an absolute path, and the tool writes outside the target folder.
- **Unsafe deserialization.** An input file is loaded through a format that runs code (`pickle`, `yaml.load` without a safe loader).
- **Secret as an argument or in the output.** A token goes through the command line, visible in the process list, or shows in the output or a log.
- **Predictable temporary file.** A temporary file has a fixed name in a shared folder, instead of `mktemp` or the stack's equivalent.

## Deliverable

The release publishes what the component's stack produces, for the systems in `systems`.

- Rust: one archive of the binaries per system, built by `cargo build --release` on that system and attached to the release.
- TypeScript: the package, published on npm.
- Python: the package, published on PyPI.

When the project has a Rust component and another in TypeScript or Python, the publication on the registry waits for the archives to be built, because a publication cannot be taken back.

Publishing on a registry goes through trusted publishing, without a token stored as a secret. Only the user can configure it, on npmjs.com or PyPI. The `wizard` skill guides this setup, to be done before the first tag.

## Prerequisites

The stack's toolchain (rustup, node, uv). No other tool.
