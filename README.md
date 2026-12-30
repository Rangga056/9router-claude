# all-ai-config

Backup of my **9router** + **Claude Code** setup. Contains every config needed to rebuild the stack on a fresh machine.

> **No secrets in this repo.** Provider OAuth tokens, API keys, and the live `ANTHROPIC_AUTH_TOKEN` were stripped. Re-add providers and create a new key during setup (steps below).

## What's inside

```
all-ai-config/
├── 9router/
│   ├── settings.json         # router settings (fallback strategy, caveman/ponytail flags, capacity adapter, ...)
│   ├── combos.json           # model combos (e.g. pasukan_gratis, claude-depseek, claude-free)
│   ├── providers.json        # which providers were connected + priority + active state
│   ├── provider-nodes.json   # custom OpenAI-compatible nodes (Modelloc)
│   └── api-keys.json         # API key names only (keys stripped)
└── claude/
    ├── settings.template.json # ~/.claude/settings.json with token placeholder
    ├── CLAUDE.md             # global instructions
    ├── mcp-servers.json      # MCP servers added to ~/.claude.json
    └── plugins.json          # opendesign plugin + marketplace
```

Reference only — **do not copy the JSON files verbatim over a live install**. Use them as checklist for what to configure in 9router UI / Claude.

---

## Prerequisites

- Windows 10/11, Git Bash or PowerShell
- Node.js 18+ (`node -v`)
- Git (`git --version`)
- Claude Code CLI (`npm i -g @anthropic-ai/claude-code`)

---

## Part 1 — Install & start 9router

1. Install 9router globally:

   ```powershell
   npm install -g 9router
   ```

2. Start it (default port `20128`, opens dashboard in browser):

   ```powershell
   9router
   ```

   Options: `9router -p 20128 -n` (no browser), `9router -t` (tray mode), `9router -l` (logs). Check with `9router --help`.

3. Open dashboard: `http://localhost:20128` (or `http://127.0.0.1:20128`).

## Part 2 — Recreate providers, nodes, keys

Data lives in `%APPDATA%\9router\db\data.sqlite` (already created by 9router). In dashboard:

1. **Providers** — connect the ones listed in `9router/providers.json` (active ones first):
   `antigravity`, `deepseek`, `nvidia`, `openrouter`, `ollama`, `byteplus`, `gemini`, `xai`, `kimi`, `bazaarlink`, `api-airforce`, `poolside` (3 accounts), `opencode-go`.
   - OAuth providers: click Connect and sign in.
   - API-key providers: paste your own key.
   - Set priority + active flag to match `providers.json`.

2. **Custom node** — add OpenAI-compatible provider per `9router/provider-nodes.json`:
   - Name: `Modelloc`, prefix `mdloc`, apiType `chat`, baseUrl `https://modeloc.com/pool/v1` + your own key.

3. **API keys** — in dashboard create keys named `opencode` and `9Remote` (names from `api-keys.json`). Copy the generated key (`sk-...`); you need it for Claude in Part 4.

4. **Combos** — recreate combos from `9router/combos.json` in dashboard (each is a named ordered model list, e.g. `pasukan_gratis`, `claude-depseek`, `claude-free`). Model IDs must match providers you enabled.

5. **Settings** — apply values from `9router/settings.json` in dashboard settings (fallback strategy `round-robin`, `cavemanEnabled`, `ponytailEnabled`, `capacityAdapter`, `providerStrategies`, `quotaVisibility`, `providerThinking`, etc.). Skip keys that don't exist in your 9router version.

## Part 3 — Windows environment variables (optional but used by tooling)

Router endpoints + timeout as user env vars:

```powershell
setx AI_PROXY "http://localhost:20128/v1"
setx ANTHROPIC_BASE_URL "http://127.0.0.1:20128/v1"
setx API_TIMEOUT_MS "900000"
```

Open a new terminal after `setx`. `ANTHROPIC_API_KEY` was also set in user env on my machine — set it to your new 9router key if other tools read it.

## Part 4 — Configure Claude Code

1. Copy template to global Claude settings and replace the placeholder:

   ```powershell
   mkdir -Force "$env:USERPROFILE\.claude" | Out-Null
   Copy-Item .\claude\settings.template.json "$env:USERPROFILE\.claude\settings.json"
   notepad "$env:USERPROFILE\.claude\settings.json"
   ```

   Replace `<YOUR_9ROUTER_API_KEY>` with the `sk-...` key created in Part 2 step 3. It maps:
   - `ANTHROPIC_BASE_URL` → `http://127.0.0.1:20128/v1`
   - `ANTHROPIC_AUTH_TOKEN` → your 9router key
   - `ANTHROPIC_DEFAULT_*_MODEL` → 9router model IDs for fable/opus/sonnet/haiku
   - `model` → `opus[1m]`

   Alternatively let 9router write `~/.claude/settings.json` for you (it generates its own key and models):

   ```powershell
   claude   # run once inside 9router dashboard -> "Connect Claude Code", or:
   9router show claude
   ```

   `9router show claude` shows what Claude Code is currently pointed at.

2. Copy global instructions:

   ```powershell
   Copy-Item .\claude\CLAUDE.md "$env:USERPROFILE\.claude\CLAUDE.md"
   ```

3. Add MCP servers to `~/.claude.json` (merge `mcpServers` from `claude/mcp-servers.json` into existing object, don't overwrite whole file):

   ```json
   "mcpServers": {
     "exa": { "type": "http", "url": "https://mcp.exa.ai/mcp" }
   }
   ```

4. Plugins: in Claude Code run `/plugin`, add marketplace `https://github.com/manalkaff/opendesign.git` named `opendesign`, install `opendesign@opendesign`. (Matches `claude/plugins.json`.)

5. Verify and run:

   ```powershell
   9router show claude
   claude
   ```

   Inside Claude Code, `/status` should show base URL `http://127.0.0.1:20128/v1` and requests should appear in 9router dashboard logs.

---

## Part 5 — Backup / restore Claude chats & session state

Claude Desktop (on 3P / 9Router) stores everything locally. Scripts in `scripts/` copy it to another machine.

- `scripts/backup-claude-chats.ps1` — run on the **source** PC. Copies:
  - `~/.claude` → `<Dest>\dot-claude` (transcripts in `projects\*\*.jsonl`, sessions, settings, plugins; excludes `cache`, `downloads`, `tmp`, `telemetry`)
  - `~/.claude.json` → `<Dest>\dot-claude.json` (MCP servers, project list)
  - `%LOCALAPPDATA%\Claude-3p` → `<Dest>\Claude-3p` (chats, sidebar, pins, working dirs); excludes secrets/auth/reset files: `ccd-session-secrets`, `plugin-mcp-auth`, `plugin-mcp`, `Cache`, `Code Cache`, `GPUCache`, `DawnGraphiteCache`, `DawnWebGPUCache`, `link-key`, `ccd-environment-config.json`, `cowork-enabled-cli-ops.json`, `host-creds-*.json`, `reset-app-data`, `Cookies`, `Cookies-journal` (locked browser cookie store, not needed)
  - Default `Dest`: `C:\Users\User-6\RanggaRepo\claude-chat-export`
  - `-Push` commits + pushes if `Dest` is a git repo; `-StopClaude` kills Claude Desktop first (close Claude Desktop manually before running from a normal PowerShell window for cleanest copy).

  ```powershell
  powershell -ExecutionPolicy Bypass -File .\scripts\backup-claude-chats.ps1
  ```

- `scripts/restore-claude-chats.ps1` — run on the **target** PC after installing Claude Desktop + 9router and quitting Claude Desktop (no sign-out):
  1. Copies `dot-claude` → `~/.claude`, `dot-claude.json` → `~/.claude.json`
  2. Deletes existing `%LOCALAPPDATA%\Claude-3p` (asks first; `-Force` skips prompt) and restores from export
  3. Start 9router, launch Claude Desktop, re-auth plugin/MCP servers that ask
  4. Keep project folder paths identical (e.g. `finata`, `kfc-apps`, `RanggaRepo`) — Claude Code maps each `.jsonl` folder to the project's absolute path; different username/drive keeps transcripts on disk but sidebar may not map them.

  ```powershell
  powershell -ExecutionPolicy Bypass -File .\scripts\restore-claude-chats.ps1 -Source D:\claude-chat-export
  ```

  Verify: in Code tab, project groups and past sessions open with full history; `git ls-files` in a backup repo shows `dot-claude/projects/.../*.jsonl` and `Claude-3p/claude-code-sessions/...`.

> **Security:** transcripts contain raw prompts, code snippets and tool output, and `.claude\settings.json` / `.claude.json` contain live tokens. If you push an export to GitHub, the repo **must be private**. The export folder is local-only in this repo (not tracked).

## Troubleshooting

- **Connection refused / ECONNREFUSED** — 9router not running. Start `9router` in another terminal.
- **401 from router** — `ANTHROPIC_AUTH_TOKEN` doesn't match an active key in 9router API keys. Create/copy key again.
- **Model not found** — model ID in `settings.json` (e.g. `ocg/deepseek-v4.1-flash[1m]`) needs matching active provider + combo in 9router. Adjust to available models via `9router show claude` / dashboard.
- **`9router show claude` outputs nothing** — run `9router` once first, check `~/.claude/settings.json` exists.
- **Port in use** — run `9router -p 20129` and update `ANTHROPIC_BASE_URL` + `AI_PROXY` to match.
