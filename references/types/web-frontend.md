# Type: web-frontend

A web application running in the browser.

## Test layers

- Unit: the logic outside rendering (vitest).
- Integration: the rendered components (vitest, with Testing Library).
- Functional: the application in a real browser, with Playwright. Playwright's `webServer` option starts the development server. The CI installs the browsers on Ubuntu, and `init` writes `browser=yes`.

## Default manual test

`npm run dev`, then open the printed address in their browser.

## CODING_STANDARDS.md sections

- **State lost on reload.** Entered data or an active filter disappears after a reload or going back.
- **Accessibility regression.** A control has no accessible name, or can no longer be reached with the keyboard.
- **Gap between browsers.** A feature works in Chromium and breaks in Firefox or WebKit.

## Security

Vulnerability classes the security reviewer looks for in the diff, at the high risk level.

- **XSS.** External data reaches the DOM through `innerHTML`, `dangerouslySetInnerHTML`, `v-html` or a `javascript:` URL, without escaping.
- **Exposed token.** An authentication token is stored in `localStorage` or in a global variable a third-party script can read.
- **Weakened security policy.** The CSP loses a directive, or gains `unsafe-inline` or `unsafe-eval`.
- **Open redirect.** The application redirects to a URL taken from the request without an allow list of hosts.
- **Secret in the shipped bundle.** A private key or an API secret enters the code sent to the browser.

## Deliverable

The release attaches no file. The tag and the release mark the version, and `deploiement.yml` puts that version into service.

## Deployment

Izanagi does not choose a host. The project writes the command that publishes the built site of a tag, in the `deployment` entry of `docs/agents/harness.md`, and `deploiement.yml` runs it by hand on a tag. As long as it is "à préciser", the workflow does not exist.

The command reads repository secrets, for example the site host's token or the project's identifier there. GitHub does not put them in its environment. The command therefore writes them as `${{ secrets.NAME }}` expressions, for example `FLY_API_TOKEN=${{ secrets.FLY_API_TOKEN }} flyctl deploy`. The `wizard` skill helps set these secrets in the repository settings.

## Prerequisites

node and npm, then `npx playwright install` for the browsers of the functional tests.
