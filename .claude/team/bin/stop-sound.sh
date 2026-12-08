#!/bin/bash
# Claude Code の応答が終わったときに、音を鳴らす hook
# （managed settings の Stop の hook。インストール先 /opt/claude-code-team/bin で動く）
# Orca の通知は、Claude Code を動かしているペインを表示している間は来ないため、音で終わりを知らせる
#
# - 音が鳴り終わるのを待たずに終わる（出力をすべて捨てて後ろで鳴らし、Claude Code を待たせない）
# - afplay・音のファイルがない（macOS 以外など）ときは、何もしない（作業は止めない）
# - 音のファイルは STOP_SOUND_FILE で差し替えられる（テストで使う。CI の ubuntu には Glass.aiff がないため）
# テスト: bash .claude/team/tests/stop-sound.test.sh
SOUND=${STOP_SOUND_FILE:-/System/Library/Sounds/Glass.aiff}
cat >/dev/null
command -v afplay >/dev/null 2>&1 || exit 0
[ -f "$SOUND" ] || exit 0
afplay "$SOUND" </dev/null >/dev/null 2>&1 &
exit 0
