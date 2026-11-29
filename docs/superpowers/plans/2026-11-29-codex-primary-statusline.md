# Codex Primary Status Line Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Add the latest-observed Codex primary used percentage to the existing two-line status line.

**Architecture:** The shell script reads its existing session input first, then makes one bounded local management GET when its private key file and loopback proxy URL are available. Its existing AWK parser extracts quota fields; shell logic ranks observed instants, validates percentage/reset, and reuses its 7-day gauge for Codex primary without changing the direct-provider gauges.

**Tech Stack:** Bash, AWK, optional curl, system date, shell test.

**Spec:** `docs/superpowers/specs/2026-11-29-codex-primary-statusline-design.md`

## Global Constraints

- Do not add Node, Bun, jq, jaq, Python, a cache, or a proxy fork to the renderer.
- Never put the management key in command arguments, logs, output, or the repository. Send it only when `ANTHROPIC_BASE_URL` equals explicit `CC_SL_PROXY_MANAGEMENT_ORIGIN=http://127.0.0.1:<port>`; disable curl's default config, redirects and proxy forwarding; bound connection and total time.
- The existing direct 5h/7d rendering remains unchanged. Codex primary is 7d, confirmed by the user; reuse the existing 7-day gauge but label this proxy credential separately. Do not assume a secondary duration.
- Select the latest valid observation before validating its window; do not fall back to another credential. Omit invalid, expired, absent, or inaccessible data.
- No commits, PRs, merges, or test runs beyond the user's specific approvals. The user requested local activation via settings. Ask separately before the GREEN run.

## Review Focus

- Different RFC3339 offsets and reversed subsecond order: select the later instant, not string or array order; test in Task 1.
- A newer credential with invalid/expired data, or conflicting data at an equal latest instant: omit the segment; test in Task 1.
- Zero percentage and future reset: display `0%`, not absent; test in Task 1.
- Key in curl arguments, non-loopback/mismatched origin, or default curl config: never send or print it; test in Task 1.
- Missing key, HTTP error with body, timeout, or truncated JSON after valid fields: preserve the entire direct-only output and silent stderr; test in Task 1.

---

### Task 1: Render a Safe Codex Primary Segment

**Files:**
- Create: `tests/codex-primary-statusline.sh` (runs the real renderer with a controlled curl boundary and a fake key fixture)
- Create: `tests/fixtures/fake-management-key.txt`
- Modify: `plugins/cc-statusline/bin/cc-statusline:16-81,195-234`
- Modify: `README.md:16-18,83-109`

**Interfaces:**
- Consumes: session JSON on stdin; `ANTHROPIC_BASE_URL` exactly equal to the explicit loopback `CC_SL_PROXY_MANAGEMENT_ORIGIN` (IPv4 `127.0.0.1` with port); `$HOME/.config/ccx/management.key` by default or `CC_SL_PROXY_MANAGEMENT_KEY_FILE` when explicitly set.
- Produces: an optional, distinct line-2 `Cx·7d` segment with the 7-day gauge, primary used percentage, observation age only when at least one minute old, and reset remaining; no change to the existing segments on error.

- [ ] **Step 1: Write a failing behavioral test.** Run the actual script with complete credential-shaped JSON from a controlled curl boundary, a fake key file and a future reset. Assert the latest-instant Codex primary renders as a distinct seven-dot `Cx·7d` segment with its used percentage, age and reset; an older value does not appear, `0%` survives, and direct 5h/7d output remains. Cover reversed subsecond ordering, unequal offsets, a conflicting tie, an invalid newest record, expired reset, missing key, mismatched/non-loopback URL, an HTTP error with a body, curl failure, and truncated JSON after valid fields. Compare failures to the direct-only baseline and require silent stderr; check the fake key is absent from curl arguments and output.
- [ ] **Step 2: Run RED only under the existing user approval.** Run `bash tests/codex-primary-statusline.sh`. Expected: it fails because the current renderer has no Codex primary 7-day segment, not because of test setup.
- [ ] **Step 3: Implement the minimum change.** Reuse `read_fields` in a separate management mode; after a complete JSON parse, emit one record per Codex credential containing observation, primary used and primary reset, including records with missing quota fields. Rank valid RFC3339 observation instants by UTC second and fractional part, select before window validation, suppress conflicting ties, then validate percentage 0–100 and future Unix reset-at. Reuse `render_window "Cx·7d" 604800 7 1` with observation time for pace and render time for reset remaining; append observation age only when at least one minute old. Read the key from a private file and pass it to curl through stdin configuration, never argv; disable default curl config and use a short deadline and exact authorized local origin. Keep failures silent and direct segments intact.
- [ ] **Step 4: Ask the user before GREEN.** With approval, rerun `bash tests/codex-primary-statusline.sh` and verify all cases pass; do not run additional test commands without approval.
- [ ] **Step 5: Update the README.** Document the optional curl-backed Codex 7-day gauge, key-file source and explicit loopback-origin requirement, and latest-observed meaning. Review the diff for comments and obsolete paths, then run the required delegate code review after edits. Do not commit.

## Activation

The configured status-line command currently targets the main marketplace checkout. The user requested local activation. After implementation and review, read the existing settings, change only the status-line command to set `CC_SL_PROXY_MANAGEMENT_ORIGIN=http://127.0.0.1:8317` and run the feature-worktree script, and check its target and syntax. A worktree edit alone is not active. Keep other settings unchanged.
