# Notice: cloudflare/security-audit-skill

The files of `references/security/`, the security parts of the type sheets, the agent `security-hunter` and the skill `audit` adapt content of [cloudflare/security-audit-skill](https://github.com/cloudflare/security-audit-skill), at commit `c1c8a8c1471069fb0e188eeaff69b8e8db6564a8` (2026-09-14). Izanagi rewrites that content in its own style and drops what needs a sandbox, Node.js or a JSON schema. Decision 178 of `docs/specs/2026-12-03-izanagi-0.12-security-audit.md` records the choice.

## Files adapted

| Izanagi file | Source files |
|---|---|
| `references/security/evidence.md` | `skills/security-audit/SKILL.md` (core principles, severity), `skills/security-audit/HUNTING.md` (candidate gate) |
| `agents/security-hunter.md`, `skills/audit/SKILL.md` | `skills/security-audit/RECONNAISSANCE.md` (reconnaissance, coverage ledger), `skills/security-audit/HUNTING.md` (hunting method, candidate gate, coverage critic) |
| `references/security/domains/supply-chain.md` | `skills/security-audit/SUPPLY-CHAIN-AND-RELEASE.md` |
| `references/security/domains/llm-agents.md` | `skills/security-audit/AI-AND-LLM.md` |
| `references/security/domains/auth-sessions.md` | `skills/security-audit/WEB-PROTOCOL-AND-AUTH.md` |
| `references/security/domains/data-isolation.md` | `skills/security-audit/DATA-ISOLATION-AND-LIFECYCLE.md` |
| `references/security/domains/resource-exhaustion.md` | `skills/security-audit/RESOURCE-EXHAUSTION-AND-AVAILABILITY.md` |
| `references/security/domains/cloud-deployment.md` | `skills/security-audit/CLOUD-AND-DEPLOYMENT.md` |
| `references/security/domains/native-memory.md` | `skills/security-audit/MEMORY-SAFETY-AND-BINARY.md` |
| "Security" sections of `references/types/*.md` | `skills/security-audit/ATTACK-CLASSES.md`, `skills/security-audit/CLIENT-SIDE.md`, `skills/security-audit/DESKTOP-MOBILE-AND-LOCAL-IPC.md` |

## Licence of the source

MIT License

Copyright (c) 2025-2026 Cloudflare, Inc.

Permission is hereby granted, free of charge, to any person obtaining a copy
of this software and associated documentation files (the "Software"), to deal
in the Software without restriction, including without limitation the rights
to use, copy, modify, merge, publish, distribute, sublicense, and/or sell
copies of the Software, and to permit persons to whom the Software is
furnished to do so, subject to the following conditions:

The above copyright notice and this permission notice shall be included in all
copies or substantial portions of the Software.

THE SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND, EXPRESS OR
IMPLIED, INCLUDING BUT NOT LIMITED TO THE WARRANTIES OF MERCHANTABILITY,
FITNESS FOR A PARTICULAR PURPOSE AND NONINFRINGEMENT. IN NO EVENT SHALL THE
AUTHORS OR COPYRIGHT HOLDERS BE LIABLE FOR ANY CLAIM, DAMAGES OR OTHER
LIABILITY, WHETHER IN AN ACTION OF CONTRACT, TORT OR OTHERWISE, ARISING FROM,
OUT OF OR IN CONNECTION WITH THE SOFTWARE OR THE USE OR OTHER DEALINGS IN THE
SOFTWARE.
