#!/bin/bash
# stop-sound.sh（managed settings の Stop の hook）のテスト（bash .claude/team/tests/stop-sound.test.sh）
# Claude Code の応答が終わったときに、macOS の afplay で Glass.aiff を鳴らすことを確かめる
# CI（ubuntu）には Glass.aiff・afplay がないため、音のファイルは STOP_SOUND_FILE で、afplay は PATH で差し替える
set -u
HOOK="$(cd "$(dirname "$0")/../bin" && pwd)/stop-sound.sh"

# mktemp が失敗したときは、ここで止める
tmp=$(mktemp -d "${TMPDIR:-/tmp}/stop-sound-test.XXXXXX") || exit 1
[ -n "$tmp" ] && [ -d "$tmp" ] || exit 1
trap 'rm -rf "$tmp"' EXIT
mkdir -p "$tmp/bin" "$tmp/slow" "$tmp/nobin"
log="$tmp/afplay.log"
sound="$tmp/Glass.aiff"
touch "$sound"
# afplay の代わりに、受け取った引数を書き残す
printf '#!/bin/bash\nprintf "%%s\\n" "$*" >>"%s"\n' "$log" >"$tmp/bin/afplay"
# 鳴り終わるまで5秒かかる afplay
printf '#!/bin/bash\nsleep 5\n' >"$tmp/slow/afplay"
chmod +x "$tmp/bin/afplay" "$tmp/slow/afplay"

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

# wait_log: 後ろで動く afplay が書き残すのを待つ（最大2秒）
wait_log() {
  local i
  for i in $(seq 1 20); do
    [ -s "$log" ] && return 0
    sleep 0.1
  done
  return 1
}

# Claude Code が hook をコマンドとして直接呼ぶため、実行できる
[ -x "$HOOK" ] && ok || ng "$HOOK に実行の権限がない"

# 差し替えないときは、macOS の Glass.aiff を鳴らす
grep -q 'STOP_SOUND_FILE:-/System/Library/Sounds/Glass.aiff}' "$HOOK" && ok || ng "差し替えないときの音が Glass.aiff でない"

# afplay があるとき: 音のファイルを引数にして呼び、何も出さずに終了コード 0
out=$(printf '%s' "$input" | STOP_SOUND_FILE="$sound" PATH="$tmp/bin:$PATH" bash "$HOOK")
status=$?
[ "$status" -eq 0 ] && ok || ng "終了コードが 0 でない（$status）"
[ -z "$out" ] && ok || ng "何か出力した（$out）"
if wait_log && [ "$(cat "$log")" = "$sound" ]; then ok; else ng "afplay を $sound で呼んでいない（$(cat "$log" 2>/dev/null)）"; fi

# 音のファイルがないときは、afplay を呼ばずに終わる
rm -f "$log"
out=$(printf '%s' "$input" | STOP_SOUND_FILE="$tmp/none.aiff" PATH="$tmp/bin:$PATH" bash "$HOOK" 2>&1)
status=$?
[ "$status" -eq 0 ] && ok || ng "音のファイルがないときに、終了コードが 0 でない（$status）"
[ -z "$out" ] && ok || ng "音のファイルがないときに、何か出力した（$out）"
sleep 0.5
[ ! -e "$log" ] && ok || ng "音のファイルがないのに afplay を呼んだ"

# 音が鳴り終わるのを待たずに終わる（Claude Code と同じく、出力（stdout・stderr）をパイプで受けて測る。afplay が5秒かかっても2秒以内に戻る）
start=$(date +%s)
out=$(printf '%s' "$input" | STOP_SOUND_FILE="$sound" PATH="$tmp/slow:$PATH" bash "$HOOK" 2>&1)
elapsed=$(( $(date +%s) - start ))
[ "$elapsed" -le 2 ] && ok || ng "音が鳴り終わるのを待った（${elapsed}秒）"

# afplay がないとき（macOS 以外）も、何も出さずに終わる
for c in bash cat; do ln -s "$(command -v "$c")" "$tmp/nobin/$c"; done
out=$(printf '%s' "$input" | STOP_SOUND_FILE="$sound" PATH="$tmp/nobin" "$tmp/nobin/bash" "$HOOK" 2>&1)
status=$?
[ "$status" -eq 0 ] && ok || ng "afplay がないときに、終了コードが 0 でない（$status）"
[ -z "$out" ] && ok || ng "afplay がないときに、何か出力した（$out）"

echo "pass=$pass fail=$fail"
[ "$fail" -eq 0 ]
