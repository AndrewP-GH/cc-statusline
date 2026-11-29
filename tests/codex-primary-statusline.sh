#!/usr/bin/env bash
set -eu
root=$(cd "$(dirname "$0")/.." && pwd)
fixtures="$root/tests/fixtures"
renderer="$root/plugins/cc-statusline/bin/cc-statusline"
now=$(date +%s)
reset=$((now + 3 * 86400))
session=$(printf '{"model":{"display_name":"Opus"},"workspace":{"current_dir":"/test"},"context_window":{"used_percentage":20},"rate_limits":{"five_hour":{"used_percentage":13,"resets_at":%s},"seven_day":{"used_percentage":26,"resets_at":%s}}}' "$((now + 7200))" "$reset")
iso() { date -u -r "$1" '+%Y-%m-%dT%H:%M:%S' 2>/dev/null || date -u -d "@$1" '+%Y-%m-%dT%H:%M:%S'; }
older="$(iso "$((now - 4000))").900Z"
newer="$(iso "$((now - 3600))").100Z"
older_offset="$(iso "$((now - 4000 + 10800))").900+03:00"
subsecond_early="$(iso "$((now - 3600))").100Z"
subsecond_late="$(iso "$((now - 3600))").900Z"
credential() { printf '{"provider":"codex","quota":{"observed_at":"%s","signals":{"X-Codex-Primary-Used-Percent":"%s","X-Codex-Primary-Reset-At":"%s"}}}' "$1" "$2" "$3"; }
fail() { printf 'FAIL: %s\n' "$1" >&2; exit 1; }
normalize() { printf '%s\n' "$1" | awk '{gsub(/\033\[[0-9;]*m/, ""); sub(/[0-9][0-9]:[0-9][0-9]:[0-9][0-9]/, "<clock>"); print}'; }
run_case() {
  local payload=$1 origin=${2:-http://127.0.0.1:8317} base=${3:-http://127.0.0.1:8317} keyfile=${4:-$fixtures/fake-management-key.txt} status=${5:-0}
  local raw
  raw=$(printf '%s\n' "$session" | env PATH="$fixtures:$PATH" ANTHROPIC_BASE_URL="$base" CC_SL_PROXY_MANAGEMENT_ORIGIN="$origin" CC_SL_PROXY_MANAGEMENT_KEY_FILE="$keyfile" CC_SL_TEST_PAYLOAD="$payload" CC_SL_TEST_CURL_STATUS="$status" TYPESAFE_API_KEY= OPENROUTER_API_KEY= AI_GATEWAY_API_KEY= bash "$renderer" 2>&1) || fail "renderer exited unsuccessfully"
  result=$(normalize "$raw")
  case "$result" in *fixture-only-key-0123456789abcdef*) fail 'management key in output' ;; esac
  [ "$(printf '%s\n' "$result" | awk 'END {print NR}')" -eq 2 ] || fail 'unexpected output or stderr'
}
assert_baseline() { [ "$result" = "$baseline" ] || fail "$1 changed direct-only output"; }
run_case '{}' 'http://127.0.0.1:9000'
baseline=$result
case "$baseline" in *'5h '*'13%'*'7d '*'26%'*) ;; *) fail 'direct limits missing from baseline' ;; esac
payload="{\"files\":[$(credential "$older_offset" 15 "$reset"),$(credential "$newer" 81 "$reset")]}"
run_case "$payload"
case "$result" in *'Cx·7d ●●●●●◑○ 81%'*'↻'*'◷'*) ;; *) fail 'latest Codex primary 7d gauge missing' ;; esac
case "$result" in *'Cx·7d '*'15%'*) fail 'older offset credential selected' ;; esac
case "$result" in *'5h '*'13%'*'7d '*'26%'*) ;; *) fail 'direct windows changed' ;; esac
payload="{\"files\":[$(credential "$(iso "$((now - 40))").100Z" 81 "$reset")]}"
run_case "$payload"
case "$result" in *'Cx·7d '*'◷'*) fail 'fresh observation age shown' ;; esac
payload="{\"files\":[$(credential "$(iso "$((now - 75))").100Z" 81 "$reset")]}"
run_case "$payload"
case "$result" in *'Cx·7d '*'◷1m'*) ;; *) fail 'older observation age missing' ;; esac
payload="{\"files\":[$(credential "$subsecond_late" 72 "$reset"),$(credential "$subsecond_early" 15 "$reset")]}"
run_case "$payload"
case "$result" in *'Cx·7d '*'72%'*) ;; *) fail 'subsecond ranking ignored' ;; esac
payload="{\"files\":[$(credential "$older" 15 "$reset"),$(credential "$newer" '' "$reset")]}"
run_case "$payload"
assert_baseline 'invalid newest quota'
payload="{\"files\":[$(credential "$newer" 72 "$reset"),$(credential "$newer" 15 "$reset")]}"
run_case "$payload"
assert_baseline 'conflicting observation tie'
payload="{\"files\":[$(credential "$newer" 0 "$reset")]}"
run_case "$payload"
case "$result" in *'Cx·7d ○○○○○○○ 0%'*) ;; *) fail 'zero usage omitted' ;; esac
payload="{\"files\":[$(credential "$newer" 81 "$((now - 20))")]}"
run_case "$payload"
assert_baseline 'expired reset'
payload="{\"files\":[$(credential "$(iso "$((now + 120))").100Z" 81 "$reset")]}"
run_case "$payload"
assert_baseline 'future observation'
payload="{\"files\":[$(credential "$newer" 81 "$reset")]}"
run_case "$payload" 'http://127.0.0.1:8317' 'http://127.0.0.1:8317' "$fixtures/missing-key"
assert_baseline 'missing key'
run_case "$payload" 'http://127.0.0.1:9000'
assert_baseline 'mismatched origin'
run_case "$payload" 'http://127.0.0.1:8317' 'http://not-loopback.example:8317'
assert_baseline 'non-loopback base URL'
run_case "$payload" 'http://127.0.0.1:8317' 'http://127.0.0.1:8317' "$fixtures/fake-management-key.txt" 22
assert_baseline 'HTTP error with body'
run_case "$payload" 'http://127.0.0.1:8317' 'http://127.0.0.1:8317' "$fixtures/fake-management-key.txt" 7
assert_baseline 'curl failure'
run_case "{\"files\":[$(credential "$newer" 81 "$reset")"
assert_baseline 'truncated JSON'
printf 'PASS: Cx·7d and direct-limit isolation\n'
