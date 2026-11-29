# Codex Primary Status Line Design

## Intent
Show the used percentage of the latest-observed Codex primary quota in the existing status line. The live local proxy already supplies this observation; session JSON does not.

## Approaches
1. Extend the existing shell/AWK parser and reuse its 7-day gauge for Codex primary. Selected: no new JSON runtime dependency and no persistent state.
2. Parse with `jaq`. Less parsing code, but requires another installed command on every machine.
3. Cache a proxy snapshot in a separate collector. Less work per render, but adds persistent state and a process.

## Behavior
- Keep existing direct 5h/7d windows and all other segments unchanged. Add a distinct `Cx·7d` primary segment on line 2 with the existing seven-dot 7-day usage/pace gauge, reset remaining (`↻`) and latest observation age (`◷` only when at least one minute old). Codex primary is the 7-day limit, as confirmed by the user; do not label it as a short window or treat it as the direct provider's 7-day window.
- Read `GET /v8/management/credentials` once per render only when `ANTHROPIC_BASE_URL` equals an explicitly configured `CC_SL_PROXY_MANAGEMENT_ORIGIN` of `http://127.0.0.1:<port>` and the private key file is readable. The current `ccx` installation stores the plaintext management key in `$HOME/.config/ccx/management.key`; it is not a CLI argument, status output, or repository file.
- Use a bounded local request with no proxy forwarding or redirects, and disable curl's default config. Reuse the AWK JSON parser in a separate management mode that emits only complete, fully parsed Codex credential records. Select the newest credential by `quota.observed_at` instant, including fractional seconds and timezone offsets, before checking its `X-Codex-Primary-Used-Percent` and `X-Codex-Primary-Reset-At` signals. Tied latest instants with conflicting quotas are ambiguous and suppress the segment. Never fill a missing field from an older credential.
- Accept percentages in the inclusive 0–100 range and future Unix reset instants. Use the observation instant, not the later render time, for the usage pace color; use the render time for reset remaining. Omit the segment for malformed, missing, expired, or future-dated observations, unavailable credentials, an absent key or curl, HTTP/auth failures, or a timeout. Do not log the key or raw management payload. No Claude proxy segment is shown until a Claude credential exists and its signals are verified.

## Scope and limits
The status-line renderer stays a shell/AWK script; `curl` is optional for the proxy-only segment. No proxy fork, persistent cache, or credential rotation. The user established Codex primary as a 7-day window; do not assume a duration for secondary. The active settings currently point to the main marketplace checkout; local activation must redirect the status-line command to the feature worktree without editing the main checkout. The first RED run was approved; ask separately before GREEN. No commits or PRs.
