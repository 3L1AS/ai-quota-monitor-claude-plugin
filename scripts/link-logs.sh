#!/usr/bin/env bash
# AI Quota Monitor — Claude Code tokens plugin.
#
# Chrome 159+ no longer lets extensions read anything inside a hidden folder
# in the home directory (~/.claude included), so the AI Quota Monitor
# extension can't read Claude Code's logs there anymore. This script keeps a
# second name for every log file in a normal folder (default ~/claude-usage):
# a hard link, not a copy. It uses no extra disk space, and new lines Claude
# Code writes show up through the link at once.
#
# Only the transcripts under projects/ (*.jsonl) are linked; nothing else in
# ~/.claude (settings, login, history) ever is. Links whose transcript Claude
# Code has deleted are removed again, so its cleanup still frees the space.
#
# Runs from Claude Code hooks in the background. Every run links whatever is
# missing, so a run that was cut short is made up by the next one.

set -u

src="${CLAUDE_CONFIG_DIR:-$HOME/.claude}/projects"
dst="${AQM_CLAUDE_LOGS:-$HOME/claude-usage}"
out="$dst/projects"

# Hook input arrives on stdin; this script doesn't need it.
[ -t 0 ] || cat >/dev/null 2>&1

[ -d "$src" ] || exit 0
# Owner-only, like ~/.claude: the links make the transcripts reachable
# through this folder, so other accounts on the computer must not get in.
umask 077
mkdir -p "$out" 2>/dev/null || exit 0
chmod 700 "$dst" "$out" 2>/dev/null

# One run at a time (Stop and SubagentStop can fire together). A lock older
# than 10 minutes is left over from a killed run.
lock="$dst/.link-logs.lock"
if ! mkdir "$lock" 2>/dev/null; then
  if [ -n "$(find "$lock" -maxdepth 0 -mmin +10 2>/dev/null)" ]; then
    rmdir "$lock" 2>/dev/null; mkdir "$lock" 2>/dev/null || exit 0
  else
    exit 0
  fi
fi
trap 'rmdir "$lock" 2>/dev/null' EXIT

linked=0 failed=0 removed=0 total=0 err=""

# Link new transcripts, and relink any that were replaced by a new file.
while IFS= read -r -d '' rel; do
  rel="${rel#./}"
  total=$((total + 1))
  [ "$src/$rel" -ef "$out/$rel" ] && continue
  # Builtins only, except ln: starting programs is slow in Git Bash.
  dir="$out/$rel"; dir="${dir%/*}"
  [ -d "$dir" ] || mkdir -p "$dir" 2>/dev/null
  if msg=$(ln -f "$src/$rel" "$out/$rel" 2>&1); then
    linked=$((linked + 1))
  else
    failed=$((failed + 1)); [ -n "$err" ] || err="$msg"
  fi
done < <(cd "$src" && find . -type f -name '*.jsonl' -print0 2>/dev/null)

# Remove links whose transcript is gone, then empty folders.
while IFS= read -r -d '' rel; do
  rel="${rel#./}"
  if [ ! -e "$src/$rel" ]; then rm -f "$out/$rel" && removed=$((removed + 1)); fi
done < <(cd "$out" && find . -type f -name '*.jsonl' -print0 2>/dev/null)
find "$out" -mindepth 1 -type d -empty -delete 2>/dev/null

{
  echo "AI Quota Monitor - Claude Code log links"
  echo "last run: $(date -u +%Y-%m-%dT%H:%M:%SZ)"
  echo "logs: $total, newly linked: $linked, removed: $removed, failed: $failed"
  [ -z "$err" ] || echo "first error: $err"
  [ "$failed" -eq 0 ] || echo "Hard links need this folder on the same drive as $src."
} > "$dst/status.txt" 2>/dev/null

[ -f "$dst/README.txt" ] || cat > "$dst/README.txt" <<'EOF'
This folder is kept by the "ai-quota-monitor-logs" Claude Code plugin of
AI Quota Monitor. It holds hard links to your Claude Code logs (the same
files, not copies, so no extra disk space), because Chrome no longer lets
extensions read them inside the hidden .claude folder.

Choose this folder in AI Quota Monitor's Settings to see your Claude Code
tokens. Uninstalling the plugin stops the updates; you can then delete this
folder - your Claude Code logs themselves stay untouched.
EOF
exit 0
