# AI Quota Monitor — Claude Code plugin

Lets the [AI Quota Monitor](https://aiquotamonitor.com) Chrome extension count your Claude Code tokens again.

Since Chrome 159 (December 2026), Chrome no longer lets websites or extensions read anything inside a hidden folder in your home directory. Claude Code keeps its logs in one: `~/.claude`. This plugin keeps those logs readable in a normal folder, `~/claude-usage`, which you then choose in the extension's Settings.

## Install

In Claude Code (terminal, desktop app or IDE extension):

```
/plugin install ai-quota-monitor-logs --marketplace 3L1AS/ai-quota-monitor-claude-plugin
```

Or from a terminal:

```
claude plugin marketplace add 3L1AS/ai-quota-monitor-claude-plugin
claude plugin install ai-quota-monitor-logs@ai-quota-monitor
```

Then start a new Claude Code session (the plugin runs when a session starts and after every reply), open AI Quota Monitor's Settings, and in the Claude Code card choose the `claude-usage` folder in your user folder:

- Windows: `%USERPROFILE%\claude-usage`
- macOS / Linux: `~/claude-usage`

The first run links all your existing logs, which can take a minute in the background. After that each run takes about a second.

## What it does

- Creates a **hard link** in `~/claude-usage/projects/` for every Claude Code transcript in `~/.claude/projects/` (`*.jsonl`, including subagent transcripts). A hard link is a second name for the same file: **no copy, no extra disk space**, and new lines Claude Code writes show up through it at once.
- Links nothing else. Your settings, login (`.credentials.json`), history and everything else in `~/.claude` are never touched.
- When Claude Code deletes old transcripts (its own cleanup, by default after 30 days), the plugin removes their links, so the space is freed as before.
- Runs in the background (`async` hooks on SessionStart, Stop and SubagentStop); it never slows down a reply. Status of the last run: `~/claude-usage/status.txt`.
- Sends nothing anywhere. The extension reads only the token numbers from these files, and only inside your browser.

**About the folder size:** File Explorer / Finder show `claude-usage` as large as your Claude Code logs (often several GB), because they add up file sizes. The data is stored once; the folder itself takes no extra space.

## Uninstall

```
claude plugin uninstall ai-quota-monitor-logs@ai-quota-monitor
```

Then delete the `claude-usage` folder. Do delete it: once the plugin is gone, nothing removes links to transcripts Claude Code has cleaned up, and those would keep using space. Your Claude Code logs themselves stay untouched.

## Requirements

- Claude Code on your computer (not Claude Code on the web: those sessions keep no logs on your machine).
- macOS and Linux: `bash` (built in). Windows: works with or without Git for Windows; without it, Claude Code runs hooks in PowerShell and the plugin's PowerShell version (`scripts/link-logs.ps1`) does the linking. On macOS/Linux the PowerShell hook simply finds no `powershell` and does nothing.
- `~/claude-usage` on the same drive as `~/.claude` (hard links can't cross drives). Set `AQM_CLAUDE_LOGS` to use another folder on the same drive.

AI Quota Monitor is an independent project and is not made by or affiliated with Anthropic. Claude and Claude Code are trademarks of Anthropic.

## License

MIT
