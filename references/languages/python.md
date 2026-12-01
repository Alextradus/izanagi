# General rules: Python

Rules for any Python project, read together with the project's `docs/standards/python.md`. A project excludes a rule with a line `Exclude: R<n>, because <reason>` in its file (`Écarte : R<n>, parce que <raison>` in a project set up before 0.10).

## R1. A caught exception is precise

An `except` block names the exceptions it knows how to handle. `except Exception` is only used at a boundary (main loop, request handler), where it logs and re-raises or returns an error.

Example: `except FileNotFoundError:` rather than `except Exception: pass`.

Source: PEP 8, Programming Recommendations (https://peps.python.org/pep-0008/#programming-recommendations).

## R2. A re-raised exception keeps its cause

An exception raised in response to another chains it with `raise … from`, so the traceback shows the origin.

Example: `except KeyError as e: raise ConfigError(f"key {key} missing") from e`.

Source: Python Tutorial, 8.5 Exception Chaining (https://docs.python.org/3/tutorial/errors.html#exception-chaining).

## R3. No mutable default value

A default argument is never a list, a dict or a mutable object: the value is shared between calls. The default is `None`, and the function creates the value.

Example: `def add(x, items=None):` then `items = [] if items is None else items`.

Source: Python Tutorial, 4.9.1 Default Argument Values (https://docs.python.org/3/tutorial/controlflow.html#default-argument-values).

## R4. A function always returns the same kind of result

If one path of a function returns a value, every path returns an explicit value, `return None` included. A function does not return a list one time and `False` another.

Example: `return None` written at the end of the function, rather than a path that falls through without `return`.

Source: PEP 8, Programming Recommendations, "Be consistent in return statements" (https://peps.python.org/pep-0008/#programming-recommendations).

## R5. A resource is opened with `with`

A file, a lock, a connection or a temporary directory is opened in a `with` block, which closes it even on an exception.

Example: `with open(path, encoding="utf-8") as f:` rather than `f = open(path)` with no guaranteed `close`.

Source: Python Tutorial, 7.2 Reading and Writing Files (https://docs.python.org/3/tutorial/inputoutput.html#reading-and-writing-files).

## R6. Public functions are annotated

The parameters and the result of a public function carry type annotations, which the project's type checker checks.

Example: `def load(path: Path) -> Config:`.

Source: PEP 484, Type Hints (https://peps.python.org/pep-0484/).

## R7. Structured data is a `dataclass`

A set of fields that travel together becomes a `dataclass` (or a `NamedTuple`), not a dict with implicit keys.

Example: `@dataclass(frozen=True) class Point: x: float; y: float` rather than `{"x": 1.0, "y": 2.0}`.

Source: Python documentation, `dataclasses` (https://docs.python.org/3/library/dataclasses.html).

## R8. A file path goes through `pathlib`

Paths are built and compared with `pathlib.Path`, not by string concatenation.

Example: `root / "data" / name` rather than `root + "/data/" + name`.

Source: Python documentation, `pathlib` (https://docs.python.org/3/library/pathlib.html).

## R9. An external command receives a list of arguments

`subprocess` receives a list of arguments, without `shell=True` as soon as part of the command comes from input.

Example: `subprocess.run(["git", "log", branch], check=True)` rather than `subprocess.run(f"git log {branch}", shell=True)`.

Source: Python documentation, `subprocess`, Security Considerations (https://docs.python.org/3/library/subprocess.html#security-considerations).

## R10. `pickle` does not read untrusted data

`pickle`, `shelve` and the formats that run code on load only read data produced by the program itself. Received data goes through JSON or a format without code.

Example: `json.loads(body)` for a request, and not `pickle.loads(body)`.

Source: Python documentation, `pickle`, security warning (https://docs.python.org/3/library/pickle.html).
