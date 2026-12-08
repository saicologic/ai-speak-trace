#!/bin/bash
# stop-sound.sh（managed settings の Stop の hook）のテスト（bash .claude/team/tests/stop-sound.test.sh）
# Claude Code の応答が終わったときに、macOS の afplay で Glass.aiff を鳴らすことを確かめる
set -u
HOOK="$(cd "$(dirname "$0")/../bin" && pwd)/stop-sound.sh"
SOUND=/System/Library/Sounds/Glass.aiff

# mktemp が失敗したときは、ここで止める
tmp=$(mktemp -d "${TMPDIR:-/tmp}/stop-sound-test.XXXXXX") || exit 1
[ -n "$tmp" ] && [ -d "$tmp" ] || exit 1
trap 'rm -rf "$tmp"' EXIT
mkdir -p "$tmp/bin"
log="$tmp/afplay.log"
# afplay の代わりに、受け取った引数を書き残す
printf '#!/bin/bash\nprintf "%%s\\n" "$*" >>"%s"\n' "$log" >"$tmp/bin/afplay"
chmod +x "$tmp/bin/afplay"

pass=0
fail=0
ok() {
  pass=$((pass + 1))
}
ng() {
  fail=$((fail + 1))
  printf 'FAIL: %s\n' "$1"
}

input='{"hook_event_name":"Stop","session_id":"s","stop_hook_active":false}'

# Claude Code が hook をコマンドとして直接呼ぶため、実行できる
[ -x "$HOOK" ] && ok || ng "$HOOK に実行の権限がない"

# wait_log: 後ろで動く afplay が書き残すのを待つ（最大2秒）
wait_log() {
  local i
  for i in $(seq 1 20); do
    [ -s "$log" ] && return 0
    sleep 0.1
  done
  return 1
}

# afplay があるとき
out=$(printf '%s' "$input" | PATH="$tmp/bin:$PATH" bash "$HOOK")
status=$?
[ "$status" -eq 0 ] && ok || ng "終了コードが 0 でない（$status）"
[ -z "$out" ] && ok || ng "何か出力した（$out）"
if wait_log && [ "$(cat "$log")" = "$SOUND" ]; then ok; else ng "afplay を $SOUND で呼んでいない（$(cat "$log" 2>/dev/null)）"; fi

# 音が鳴り終わるのを待たずに終わる（afplay が3秒かかっても、1秒以内に戻る）
mkdir -p "$tmp/slow"
printf '#!/bin/bash\nsleep 3\n' >"$tmp/slow/afplay"
chmod +x "$tmp/slow/afplay"
start=$(date +%s)
printf '%s' "$input" | PATH="$tmp/slow:$PATH" bash "$HOOK" >/dev/null
elapsed=$(( $(date +%s) - start ))
[ "$elapsed" -le 1 ] && ok || ng "音が鳴り終わるのを待った（${elapsed}秒）"

# afplay がないとき（macOS 以外）も、何も出さずに終わる
mkdir -p "$tmp/nobin"
for c in bash cat; do ln -s "$(command -v "$c")" "$tmp/nobin/$c"; done
out=$(printf '%s' "$input" | PATH="$tmp/nobin" "$tmp/nobin/bash" "$HOOK" 2>&1)
status=$?
[ "$status" -eq 0 ] && ok || ng "afplay がないときに、終了コードが 0 でない（$status）"
[ -z "$out" ] && ok || ng "afplay がないときに、何か出力した（$out）"

echo "pass=$pass fail=$fail"
[ "$fail" -eq 0 ]
