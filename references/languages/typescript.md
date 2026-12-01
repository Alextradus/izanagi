# General rules: TypeScript

Rules for any TypeScript or JavaScript project, read together with the project's `docs/standards/typescript.md`. A project excludes a rule with a line `Exclude: R<n>, because <reason>` in its file (`Écarte : R<n>, parce que <raison>` in a project set up before 0.10).

## R1. External data is validated before it is typed

Data that comes from outside (JSON, network response, local storage, environment variable) arrives as `unknown` and is validated before use. The announced type proves nothing at runtime.

Example: `const raw: unknown = await response.json();` then a schema or a type guard, rather than `const user = (await response.json()) as User;`.

Source: TypeScript Handbook, "Narrowing" (https://www.typescriptlang.org/docs/handbook/2/narrowing.html).

## R2. `as` does not silence the compiler

A type assertion `as` is only used after a check the compiler cannot see, never to make a type error go away.

Example: `if (el instanceof HTMLInputElement) { el.value = "" }` rather than `(el as HTMLInputElement).value = ""`.

Source: TypeScript Handbook, "Everyday Types", Type Assertions (https://www.typescriptlang.org/docs/handbook/2/everyday-types.html#type-assertions).

## R3. A state is modelled as a discriminated union

An object that goes through several states has a discriminant field and one shape per state, rather than optional fields that combine badly.

Example: `type Loading = { state: "waiting" } | { state: "ok"; data: T } | { state: "error"; message: string }`.

Source: TypeScript Handbook, "Narrowing", Discriminated unions (https://www.typescriptlang.org/docs/handbook/2/narrowing.html#discriminated-unions).

## R4. A `switch` on a union is exhaustive

A `switch` on a discriminated union ends with a `default` case that assigns the value to `never`, so that an added variant breaks compilation.

Example: `default: { const never_: never = state; throw new Error(never_); }`.

Source: TypeScript Handbook, "Narrowing", Exhaustiveness checking (https://www.typescriptlang.org/docs/handbook/2/narrowing.html#exhaustiveness-checking).

## R5. What a function does not modify is `readonly`

An array or object parameter that a function does not modify is declared `readonly`, so the compiler guarantees it to the caller.

Example: `function total(lines: readonly Line[]): number`.

Source: TypeScript Handbook, "Object Types", readonly Properties (https://www.typescriptlang.org/docs/handbook/2/objects.html#readonly-properties).

## R6. Each promise is awaited or its rejection handled

A promise is awaited with `await`, returned to the caller, or followed by a `.catch`. A promise started with no follow-up loses its error.

Example: `void send(evt).catch(log);` rather than `send(evt);` in an event handler.

Source: MDN, "Using promises", Error handling (https://developer.mozilla.org/en-US/docs/Web/JavaScript/Guide/Using_promises#error_handling).

## R7. No `Object`, `Function` or `{}` as a type

A signature uses neither `Object`, nor `Function`, nor `{}`: they accept almost anything. It gives the real type, or `unknown`.

Example: `callback: (error: Error | null) => void` rather than `callback: Function`.

Source: TypeScript, "Do's and Don'ts", General Types (https://www.typescriptlang.org/docs/handbook/declaration-files/do-s-and-don-ts.html#general-types).

## R8. An optional parameter rather than overloads

Two overloads that differ only by a final parameter become one signature with that parameter optional.

Example: `diff(one: string, two: string, ignoreWhitespace?: boolean)` rather than two declarations.

Source: TypeScript, "Do's and Don'ts", Use Optional Parameters (https://www.typescriptlang.org/docs/handbook/declaration-files/do-s-and-don-ts.html#use-optional-parameters).

## R9. A callback whose result is ignored returns `void`

The type of a callback whose result the caller ignores returns `void`, not `any`, so nobody uses it by mistake.

Example: `function each(list: Item[], f: (item: Item) => void): void`.

Source: TypeScript, "Do's and Don'ts", Return Types of Callbacks (https://www.typescriptlang.org/docs/handbook/declaration-files/do-s-and-don-ts.html#return-types-of-callbacks).

## R10. A generic type uses its parameter

A type parameter appears in at least two positions of the signature, or in the returned type. Otherwise it links nothing and is replaced by the concrete type.

Example: `function first<T>(list: T[]): T | undefined`, and not `function read<T>(key: string): T`.

Source: TypeScript, "Do's and Don'ts", Generics (https://www.typescriptlang.org/docs/handbook/declaration-files/do-s-and-don-ts.html#generics).
