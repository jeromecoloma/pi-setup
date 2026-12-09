# pi config

Portable configuration for the [pi](https://pi.dev) coding agent (`@earendil-works/pi-coding-agent`). Clone it on any macOS or Linux machine and run `./install.sh` to get the same setup.

## What is included

| Repo file | Linked to | Purpose |
|---|---|---|
| `agent/settings.json` | `~/.pi/agent/settings.json` | Default provider and model, the package list, built-in MCP turned off |
| `agent/AGENTS.md` | `~/.pi/agent/AGENTS.md` | Short global instructions applied in every project |
| `agent/extensions/pi-permission-system/config.json` | `~/.pi/agent/extensions/pi-permission-system/config.json` | Permission policy for `@gotgenes/pi-permission-system` |
| `bin/pi-env` | (not linked) | Starts pi with the variables from the repo's `.env` |
| `install.sh` | | Installs pi, links the files above, installs the packages |

Every file under `agent/` is linked into the agent directory at the same relative path. The agent directory is `~/.pi/agent`, or `$PI_CODING_AGENT_DIR` when set.

Default model: provider `anthropic`, model `claude-sonnet-5-5` (Claude Sonnet 5.5).

Packages (the `packages` field of `agent/settings.json` is the only list):

- `pi-slate` - UI layer. Owns the `editor`, `sidebar` and `tool-cards` surfaces by default. Needs pi 1.4 or newer.
- `pi-subagents` - subagents.
- `pi-mcp-adapter` - MCP servers through one `mcp` proxy tool. Replaces pi's built-in MCP.
- `pi-web-access` - web search and fetch. Works without API keys (Exa).
- `cc-safety-net` - blocks destructive commands and secret access.
- `@narumitw/pi-plan-mode` - `/plan` read-only planning mode.
- `@juicesharp/rpiv-todo` - `todo` tool and `/todos`.
- `@juicesharp/rpiv-ask-user-question` - `ask_user_question` tool.
- `pi-lens` - linters, formatters and language servers after each edit.
- `@gotgenes/pi-permission-system` - allow, ask or deny rules for tools, bash, paths and MCP.

## New machine

Needs Node.js 22.19 or newer with npm, and git.

1. `git clone <this repo> ~/pi-config` (any location works)
2. `cd ~/pi-config && ./install.sh`
3. Set the API key (next section).
4. Run `pi` (or `bin/pi-env` if the key is in `.env`).

`install.sh` is safe to run again. It:

- checks node and npm
- installs pi with `npm install -g --ignore-scripts @earendil-works/pi-coding-agent` if `pi` is not on `PATH`, and checks pi is 1.4 or newer
- links each file under `agent/` into the agent directory. An existing file or a link to somewhere else is moved to `~/.pi/agent/backups/<timestamp>/` first. Nothing is deleted.
- runs `pi install` for each package in `agent/settings.json`

## API key

Pi reads `ANTHROPIC_API_KEY` from the process environment. It does not read `.env` files. A key saved with `/login` or `pi auth login anthropic --api-key` goes to `~/.pi/agent/auth.json` instead, which stays outside this repo. When both exist, the `auth.json` key wins over the environment variable.

Pick one:

- Shell environment: add `export ANTHROPIC_API_KEY=...` to your shell profile, then run `pi`.
- Repo `.env`: `cp .env.example .env`, fill in `ANTHROPIC_API_KEY`, then start pi with `bin/pi-env` instead of `pi`. It loads `.env` and runs `pi` with the same arguments. To make it the default: `alias pi="$HOME/pi-config/bin/pi-env"` (use your clone path). A key already in the shell is kept when `.env` leaves it blank.

Check without calling the model: `pi auth check --provider anthropic` (or `bin/pi-env auth check --provider anthropic`) prints `ready` when a key is found.

`.env`, `auth.json` and sessions are git-ignored. Never commit a key.

## Add or remove a package

`agent/settings.json` is linked, so pi's package commands edit the repo file directly:

```bash
pi install npm:<name>     # adds it to agent/settings.json and installs it
pi remove npm:<name>      # removes it from agent/settings.json
git diff agent/settings.json
git commit -am "Add <name>"
```

On other machines, `git pull && ./install.sh` installs what was added. A package removed on another machine stops loading after `git pull`; its installed files stay under `~/.pi/agent/npm`. Versions are not pinned; use `npm:<name>@<version>` to pin one. `pi update --extensions` updates unpinned packages.

If a package needs its own config file, put it under `agent/` at the path it expects relative to `~/.pi/agent` and run `./install.sh` again.

## Things to know

- Pi writes some of its own state into `settings.json`, for example `lastChangelogVersion`, `extensionChangelogVersions`, or a model saved with `Ctrl+S` in `/model`. These show up in `git diff`. Commit the preferences you want everywhere and discard the rest. Do not commit `deviceId` if it appears: it identifies one installation.
- MCP servers: pi's built-in MCP is turned off (`"-builtin:mcp"` in `extensions`) because `pi-mcp-adapter` replaces it. Add servers with `/mcp-adapter setup`, `pi mcp add`, a project `.mcp.json`, or `~/.config/mcp/mcp.json`. To re-enable the built-in after removing the adapter, delete the `-builtin:mcp` entry.
- pi-slate saves its settings to `~/.pi/agent/pi-slate.json` by replacing the file, which would break a link, so that file is not kept in this repo. Its defaults already select `editor`, `sidebar` and `tool-cards`.
- Permission policy (`agent/extensions/pi-permission-system/config.json`): everything is allowed except that bash commands ask, `rm -rf` is denied, `.env` files and `~/.ssh` are denied, MCP calls ask, and paths outside the working directory ask. Machine-only changes go in `config.local.json` next to it (the `/permission-system` menu writes there).
- `cc-safety-net` and `pi-permission-system` both check tool calls. A call runs only if both allow it, so approving a permission prompt does not override a cc-safety-net block. Both block the agent from reading `.env` files.
- `pi-subagents` runs subagents as separate pi processes. `pi-permission-system` cannot forward their `ask` prompts to you, so a subagent's bash command that would ask is refused. Give the agent a `permission:` block in its frontmatter, or allow the commands it needs in the policy.
- `/plan` mode denies extension and MCP tools while planning unless you allow them with `/plan tools`.

## Testing install.sh without touching ~/.pi

```bash
SB="$PWD/.sandbox"; mkdir -p "$SB/home" "$SB/npm-global"
HOME="$SB/home" npm_config_prefix="$SB/npm-global" PATH="$SB/npm-global/bin:$PATH" ./install.sh
```

`.sandbox/` is git-ignored.

## References

Pi docs ship in the npm package under `docs/` and at <https://github.com/earendil-works/pi/tree/main/packages/coding-agent/docs>:

- `configuration.md` - agent directory `~/.pi/agent`, `PI_CODING_AGENT_DIR`, `settings.json`, `auth.json`, `AGENTS.md`
- `settings.md` - `defaultProvider`, `defaultModel`, `packages`, `extensions` (`-builtin:mcp`)
- `packages.md` and `cli.md` - `pi install` writes to `~/.pi/agent/settings.json`, `pi list`, `pi remove`, `pi update --extensions`
- `providers.md` and `models.md` - `ANTHROPIC_API_KEY`, `auth.json`, credential order
- `quickstart.md` - npm install command
