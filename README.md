# Transformer

Transformer is a local-only audio preparation tool for DJ music libraries. It runs as an installable offline PWA or an Electron desktop application.

The product principle is local-first processing: audio files must never be uploaded to a server. Conversion, validation, reporting, and audit logging are designed to run in the browser using worker-isolated WebAssembly-based FFmpeg.

## Download

Install the latest published macOS desktop beta from Terminal on Apple Silicon or Intel Macs:

```bash
curl -fsSL https://raw.githubusercontent.com/lhommeduchili/transformer/main/install.sh | bash
```

The installer verifies the published SHA-256 checksum and the app's code signature before installing `Transformer.app` to `/Applications` or `~/Applications`. To upgrade, quit Transformer and rerun the same command. If macOS blocks the self-signed beta on first launch, go to **System Settings → Privacy & Security → Open Anyway**. For manual macOS downloads and the Windows x64 installer, see [GitHub Releases](https://github.com/lhommeduchili/transformer/releases).

## Current Phase

Post-Phase 11 hardening. The baseline workflow is implemented; release validation and documented gap closure remain active.

The project now has a Vite, React, TypeScript, test, lint, build, E2E, and architecture-check scaffold plus pure domain models, local file import, browser capability detection, bounded local header inspection, AIFF-first DJ presets, compatibility validation, filename sanitization, output filename previews, queue planning, queue controls, worker-isolated FFmpeg.wasm conversion infrastructure, output folder selection, download fallback writing, real conversion-to-output executor wiring, preserved text metadata/artwork for DJ-safe AIFF/MP3 outputs, local JSON conversion reports, UX hardening for recovery, control guidance, keyboard flow, and progress announcements, a documented brutal/minimal local workbench visual baseline, performance guardrails for large batch planning/reporting and active-file-only conversion reads, and production readiness checklists for release validation.

## Primary Documents

- `.ai/`: shared rules for all AI-assisted development tools.
- `.antigravity/rules/`: Antigravity-specific project rules.
- `.claude/CLAUDE.md`: Claude project instructions.
- `.gemini/GEMINI.md`: Gemini project instructions.
- `.chatgpt/instructions.md`: ChatGPT project instructions.
- `docs/product/prd.md`: product requirements document.
- `docs/architecture/system-architecture.md`: system architecture.
- `docs/architecture/domain-model.md`: domain model.
- `docs/architecture/processing-pipeline.md`: conversion pipeline.
- `docs/ux/visual-design.md`: current visual design direction and UI review checklist.
- `docs/testing/testing-strategy.md`: testing strategy.
- `docs/operations/project-handoff.md`: current state, key files, known limitations, and next work.
- `docs/operations/production-readiness.md`: release-readiness checklist.
- `docs/operations/manual-release-test.md`: manual release test script.
- `docs/operations/offline-distribution.md`: PWA, desktop packaging, self-signing, and release instructions.
- `docs/operations/github-release-setup.md`: step-by-step GitHub secrets, Pages, and prerelease setup.
- `docs/adr/`: architectural decision records.

## Non-Negotiable Constraints

- TypeScript everywhere.
- Strict TypeScript mode.
- No audio uploads.
- No business logic in UI components.
- Domain layer must remain framework-independent.
- Long-running processing must be cancellable, observable, and recoverable.
- Browser memory pressure must be treated as a first-class design constraint.
- Accessibility, privacy, and testability are product requirements.
- Preserve the documented visual design baseline for UI changes.

## Development Commands

- `npm run dev`: start local development server.
- `npm run format:check`: check formatting.
- `npm run typecheck`: run TypeScript project checks.
- `npm run lint`: run ESLint.
- `npm run test:run`: run unit tests.
- `npm run arch`: run architecture boundary checks.
- `npm run build`: build the production bundle.
- `npm run test:e2e`: run Playwright E2E and accessibility smoke tests.
- `npm run desktop`: build and run the Electron desktop app.
- `npm run make:desktop`: build desktop installers for the host platform.
- `npm run test:electron`: smoke-test an existing packaged desktop app.

# transformer
