# General rules: Rust

Rules for any Rust project, read together with the project's `docs/standards/rust.md`. A project excludes a rule with a line `Exclude: R<n>, because <reason>` in its file (`Écarte : R<n>, parce que <raison>` in a project set up before 0.10).

## R1. A library returns typed errors

A public function of a library returns an error of a type the caller can inspect, not a `String` nor a `Box<dyn Error>`.

Example: `fn read(path: &Path) -> Result<Config, ConfigError>`, where `ConfigError` is an enum that implements `std::error::Error`.

Source: Rust API Guidelines, C-GOOD-ERR (https://rust-lang.github.io/api-guidelines/interoperability.html#c-good-err).

## R2. A panic only guards a proven invariant

Outside tests, `unwrap` and `expect` are only used where the code proves the value exists. `expect` then states the invariant. An error the caller can cause goes through `Result`.

Example: `let first = list.first().expect("non-empty list: checked by the constructor");`

Source: The Rust Programming Language, chapter 9.3 "To panic! or Not to panic!" (https://doc.rust-lang.org/book/ch09-03-to-panic-or-not-to-panic.html).

## R3. An identifier or a unit has its own type

An identifier, a duration or a quantity in a unit carries a dedicated type, so the compiler refuses to mix them.

Example: `struct CustomerId(u64);` and `struct OrderId(u64);` instead of two `u64`.

Source: Rust API Guidelines, C-NEWTYPE (https://rust-lang.github.io/api-guidelines/type-safety.html#c-newtype).

## R4. A boolean argument becomes an enum

A `bool` parameter of a public function, whose meaning cannot be read at the call site, becomes an enum with two variants.

Example: `open(path, Mode::Read)` rather than `open(path, true)`.

Source: Rust API Guidelines, C-CUSTOM-TYPE (https://rust-lang.github.io/api-guidelines/type-safety.html#c-custom-type).

## R5. A function that does not keep the data borrows it

A function that reads data without keeping it takes a borrow (`&str`, `&[T]`, `&Path`), and lets the caller decide about copies.

Example: `fn count_words(text: &str) -> usize` rather than `fn count_words(text: String) -> usize`.

Source: Rust API Guidelines, C-CALLER-CONTROL (https://rust-lang.github.io/api-guidelines/flexibility.html#c-caller-control).

## R6. A public type implements the common traits that make sense

A public type implements `Debug`, and `Clone`, `PartialEq`, `Eq`, `Hash` or `Default` when they make sense for it. A client cannot add them itself.

Example: `#[derive(Debug, Clone, PartialEq, Eq)] pub struct Version { … }`.

Source: Rust API Guidelines, C-COMMON-TRAITS (https://rust-lang.github.io/api-guidelines/interoperability.html#c-common-traits).

## R7. A conversion goes through `From` or `TryFrom`

A conversion between two types is written with `From`, `TryFrom` or `AsRef`, not with a method named for the occasion.

Example: `impl TryFrom<&str> for Colour` rather than `Colour::from_text(&str)`.

Source: Rust API Guidelines, C-CONV-TRAITS (https://rust-lang.github.io/api-guidelines/interoperability.html#c-conv-traits).

## R8. A type with an invariant keeps its fields private

The fields of a struct whose values must follow a rule stay private. A constructor checks the rule.

Example: `pub struct Percentage(u8);` with `pub fn new(v: u8) -> Option<Percentage>` that refuses a value above 100.

Source: Rust API Guidelines, C-STRUCT-PRIVATE (https://rust-lang.github.io/api-guidelines/future-proofing.html#c-struct-private).

## R9. The documentation states errors and panics

The documentation of a public function that returns an error or can panic has an `# Errors` or `# Panics` section that says in which cases.

Example: `/// # Errors` then `/// Returns ConfigError::Missing if the file does not exist.`

Source: Rust API Guidelines, C-FAILURE (https://rust-lang.github.io/api-guidelines/documentation.html#c-failure).

## R10. Each `unsafe` block says why it is safe

Each `unsafe` block is preceded by a `// SAFETY:` comment that names the invariant it depends on and says why it holds at that place.

Example: `// SAFETY: i < self.len(), checked two lines above.` before `unsafe { self.get_unchecked(i) }`.

Source: The Rustonomicon, "Working with Unsafe" (https://doc.rust-lang.org/nomicon/working-with-unsafe.html).
