# Engine: Phaser

Phaser 3, in TypeScript, for the browser. Read together with `references/types/game.md`, `references/types/web-frontend.md` and `references/languages/typescript.md`.

## Stack

The component has the stack `typescript`, from `templates/typescript/`, with `browser=yes`. Phaser is a dependency in `package.json`, pinned by the lock file.

## Verification

- Format, lint and audit: those of the TypeScript stack.
- Unit and integration: the rules and the state in plain TypeScript modules, outside the `Scene` classes, with vitest. Phaser needs a canvas, so code that only runs inside a `Scene` cannot be tested without a browser.
- Functional: Playwright loads the built page, waits for the game's canvas, and fails on any console error during start-up. Rendering and game feel stay with the manual test.

## Export

`npm run build` (Vite) writes a static site in `dist/`. The game is deployed like a web front end: `init` asks the deployment question of `references/types/web-frontend.md`, and the `deployment` key holds the answer.

## Git LFS

The extensions to put in Git LFS are in `templates/game/lfs/phaser.txt`. Tilemaps and atlases in JSON are text and stay out of LFS.

## MCP

Checked on 2026-12-04.

- `@phaserjs/editor-mcp-server` (https://github.com/phaserjs/editor-mcp-server), official, still in development. Lists, opens, creates and saves the scenes of Phaser Editor v5. It works only while Phaser Editor v5 runs. Install: `npx @phaserjs/editor-mcp-server`.
- Playwright MCP (https://github.com/microsoft/playwright-mcp), official from Microsoft, not specific to Phaser. Opens the game in a browser, clicks, types and reads the console. Install: `npx @playwright/mcp`.

## Prerequisites

- Node and npm of the TypeScript stack.
- The Playwright browsers (`npx playwright install`), for the functional layer.

## CODING_STANDARDS.md sections

- **Listener kept after a scene stops.** A scene adds a listener on `this.input`, `this.events` or `this.game.events` without removing it on `shutdown`, and the handler runs twice once the scene restarts.
- **Rule written inside a `Scene`.** A rule lives in `update` or in a callback of the scene, so no unit test can reach it.
