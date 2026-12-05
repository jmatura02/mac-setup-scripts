# Claude Code, ponytail plugin, Proton Mail, Neovim, git: scripted install on macOS 27 (Dec 2026)

Notes: Homebrew data comes from the formulae.brew.sh JSON API (`https://formulae.brew.sh/api/cask/<token>.json`, `.../api/formula/<name>.json`), fetched 2026-12-05. Facts about the local machine come from read-only inspection of `~/.claude/plugins/*.json` and `~/.claude/settings.json`.

## Q1. Claude Code install options on macOS: which is recommended, auto-update, install paths, clean uninstall

### Takeaway
Anthropic recommends the native installer (`curl -fsSL https://claude.ai/install.sh | bash`). It installs to `~/.local/bin/claude`, which is a symlink into `~/.local/share/claude/versions/`, and it updates itself in the background. The Homebrew casks are `claude-code` (stable channel) and `claude-code@latest` (latest channel). They do not auto-update unless you set `CLAUDE_CODE_PACKAGE_MANAGER_AUTO_UPDATE=1`. npm (`@anthropic-ai/claude-code`) is listed under "advanced" options.

### Cited Findings
- The docs label the native install "Recommended". The command for macOS/Linux/WSL is `curl -fsSL https://claude.ai/install.sh | bash`. "Native installations automatically update in the background." — [Advanced setup](https://code.claude.com/docs/en/setup)
- Installer variants: `curl -fsSL https://claude.ai/install.sh | bash -s stable` for the stable channel, or `... | bash -s 2.1.89` for a specific version. "The channel you choose at install time becomes your default for auto-updates." — [Advanced setup](https://code.claude.com/docs/en/setup)
- Native layout: "the native installer manages the launcher at `~/.local/bin/claude` as a symlink into `~/.local/share/claude/versions/`". It keeps the 2 newest versions and deletes older ones. — [Advanced setup](https://code.claude.com/docs/en/setup)
- If `claude` is "not found" after install, the install directory isn't on PATH yet. Open a new terminal or fix PATH (`~/.local/bin`). — [Advanced setup](https://code.claude.com/docs/en/setup)
- Homebrew: `brew install --cask claude-code`. "Homebrew offers two casks. `claude-code` tracks the stable release channel, which is typically about a week behind ... `claude-code@latest` tracks the latest channel." — [Advanced setup](https://code.claude.com/docs/en/setup)
- "Homebrew installations do not auto-update. Run `brew upgrade claude-code` or `brew upgrade claude-code@latest`". Opt-in: "set `CLAUDE_CODE_PACKAGE_MANAGER_AUTO_UPDATE` to `1`. Claude Code then runs the upgrade in the background". Homebrew keeps old versions, so run `brew cleanup`. Known issue: Claude Code may announce an update before the cask has it. — [Advanced setup](https://code.claude.com/docs/en/setup)
- The Homebrew cask's channel follows the cask name, not the `autoUpdatesChannel` setting. — [Advanced setup](https://code.claude.com/docs/en/setup)
- Cask API data, 2026-12-05: `claude-code` is at 2.1.332 and `claude-code@latest` at 2.1.337. Both link the `claude` binary to `$HOMEBREW_PREFIX/bin/claude` (`/opt/homebrew/bin/claude` on Apple Silicon), and `auto_updates` is not set. `zap` trashes `~/.cache/claude`, `~/.claude.json*`, `~/.config/claude`, `~/.local/bin/claude`, `~/.local/share/claude`, `~/.local/state/claude` and `~/Library/Caches/claude-cli-nodejs`. It runs `rmdir ~/.claude`, which removes the folder only if it is empty. — [formulae.brew.sh cask API: claude-code](https://formulae.brew.sh/api/cask/claude-code.json), [claude-code@latest](https://formulae.brew.sh/api/cask/claude-code@latest.json)
- npm: `npm install -g @anthropic-ai/claude-code@latest`. It requires Node.js 22+ and installs the same native binary. Don't use `sudo`. To upgrade, re-run the same command, not `npm update -g`. — [Advanced setup](https://code.claude.com/docs/en/setup)
- Release channel setting: `{"autoUpdatesChannel": "stable"}` (the default is `"latest"`). Disable auto-update with `{"env": {"DISABLE_AUTOUPDATER": "1"}}`. `DISABLE_UPDATES` blocks every update path. — [Advanced setup](https://code.claude.com/docs/en/setup)
- Verify the install: `claude --version`, which prints e.g. `2.1.211 (Claude Code)`. `claude doctor` gives read-only diagnostics. — [Advanced setup](https://code.claude.com/docs/en/setup)
- Uninstall, native: `rm -f ~/.local/bin/claude` and `rm -rf ~/.local/share/claude`. Homebrew: `brew uninstall --cask claude-code` or `brew uninstall --cask claude-code@latest`. npm: `npm uninstall -g @anthropic-ai/claude-code`. — [Advanced setup](https://code.claude.com/docs/en/setup)
- Remove config/state: `rm -rf ~/.claude` and `rm ~/.claude.json`. Per project: `rm -rf .claude` and `rm -f .mcp.json`. Warning from the docs: the VS Code extension, the JetBrains plugin and the Desktop app also write to `~/.claude/` and recreate it, so uninstall those first. — [Advanced setup](https://code.claude.com/docs/en/setup)
- An account is needed to use Claude Code: Pro, Max, Ultra, Team, Enterprise or Console (the free plan does not include it). You log in by running `claude` and following the browser prompts. — [Advanced setup](https://code.claude.com/docs/en/setup)
- Local machine (read-only check): `claude` resolves to `~/.local/bin/claude -> ~/.local/share/claude/versions/2.1.337`, so this machine uses the native install. No claude cask is installed. — local inspection

### Inferences
- Idempotency checks for scripts:
  - Native: `[ -x "$HOME/.local/bin/claude" ]` or `command -v claude`.
  - Brew: `brew list --cask claude-code >/dev/null 2>&1`.
  - Re-running `install.sh` appears to be safe, since it installs or links the current version, but the docs don't explicitly call it idempotent.
- Pick one method. Installing both native and brew puts two `claude` binaries on PATH, and the docs point to "Check for conflicting installations" when `claude` still runs after an uninstall.
- For a script that wants "auto-updating Claude Code" with no extra settings, native is the simplest path. With brew you would also have to export `CLAUDE_CODE_PACKAGE_MANAGER_AUTO_UPDATE=1`, for example in settings.json `env`.
- `brew uninstall --zap --cask claude-code` removes most state but leaves a non-empty `~/.claude`, because zap uses `rmdir` there. A full revert still needs `rm -rf ~/.claude`.

### Gaps
- The source of `install.sh` wasn't checked, so I haven't confirmed whether it edits shell rc files to add `~/.local/bin` to PATH, or how it behaves on a re-run.

## Q2. Installing a plugin non-interactively from the CLI, and whether it works before login

### Takeaway
Use `claude plugin marketplace add <owner/repo>` and then `claude plugin install <plugin>@<marketplace>`. Both are plain shell subcommands made for setup scripts. Since v2.1.292 there is a one-step form: `claude plugin install <plugin> --marketplace <owner/repo>`. Both commands are documented as idempotent (exit 0 when the marketplace or plugin is already there). The docs never say that login is required for them.

### Cited Findings
- "Run `claude plugin install` in your shell to install a plugin without starting a Claude Code session, for example from a setup script." User scope is the default. `--scope project|local` changes it. — [Install and manage plugins](https://code.claude.com/docs/en/discover-plugins)
- "On a machine where no one has opened an interactive Claude Code session yet, the official marketplace isn't registered, so a script that installs from it runs `claude plugin marketplace add anthropics/claude-plugins-official` before the install." — [Install and manage plugins](https://code.claude.com/docs/en/discover-plugins)
- One step: `claude plugin install deploy-helper --marketplace your-org/plugins` (v2.1.292+). "The shell command adds the marketplace without a confirmation step." — [Install and manage plugins](https://code.claude.com/docs/en/discover-plugins)
- `claude plugin marketplace add <source> [--scope user|project|local] [--sparse ...] [--json]`. A repeat add prints `Marketplace '<name>' already on disk — declared in ... settings` and exits `0`. — [Plugin CLI reference](https://code.claude.com/docs/en/plugins/cli-reference.md)
- `claude plugin install`: if the plugin is already installed it prints `Plugin "x@m" is already installed (scope: ...)` and exits `0`. `-y/--yes` accepts a `command`-source install prompt, which is needed in scripts. All subcommands exit `0` on success and `1` on failure. `claude plugins` is an alias. — [Plugin CLI reference](https://code.claude.com/docs/en/plugins/cli-reference.md)
- Plugins installed from the shell "load the next time you start Claude Code, or when you run `/reload-plugins`". — [Install and manage plugins](https://code.claude.com/docs/en/discover-plugins)
- `claude plugin marketplace add` writes the marketplace to `extraKnownMarketplaces` in user settings and also to disk (`~/.claude/plugins/known_marketplaces.json`). — [Plugin loading reference](https://code.claude.com/docs/en/plugins/loading.md)
- Uninstall: `claude plugin uninstall <plugin> [--scope ...]` (aliases `remove`, `rm`). It deletes the plugin's options, secrets and `~/.claude/plugins/data/<id>/` when removed from its last scope. `claude plugin marketplace remove <name>` also uninstalls every plugin from that marketplace and removes their `enabledPlugins` entries. — [Plugin CLI reference](https://code.claude.com/docs/en/plugins/cli-reference.md)
- Inside `claude -p`, `/plugin` is unavailable, so use the `claude plugin` shell commands. — [Install and manage plugins](https://code.claude.com/docs/en/discover-plugins)
- Listing: `claude plugin list` (supports `--json`) and `claude plugin marketplace list --json`. — [Plugin CLI reference](https://code.claude.com/docs/en/plugins/cli-reference.md)

### Inferences
- Pre-login: marketplace add and install fetch from git (GitHub over SSH or HTTPS using local git credentials) and write local JSON. The docs describe them as running "without starting a Claude Code session" and never mention sign-in, so they very likely work before `claude` login. Only claude.ai-synced plugins and `--claudeai` marketplaces depend on the claude.ai sign-in.
- Script check: `claude plugin list --json | grep -q '"ponytail@ponytail"'`. Or just rely on install exiting 0 when the plugin is already installed.

### Gaps
- I found no explicit doc statement that `claude plugin install` works with no credentials at all, and I didn't test it on a logged-out machine.
- On a brand-new machine with no `~/.claude` folder, the docs don't say whether the first `claude` CLI run shows onboarding or trust prompts that would block a script. The doc wording ("from a setup script") suggests it doesn't.

## Q3. Plugin and marketplace auto-update: how to enable it for a third-party marketplace, and the exact settings JSON

### Takeaway
Third-party marketplaces have auto-update off by default. To turn it on non-interactively, set `"autoUpdate": true` on the marketplace's entry under `extraKnownMarketplaces` in `~/.claude/settings.json`. The other route is the `/plugin` → Marketplaces toggle, which writes `autoUpdate` to `known_marketplaces.json` (and to settings when the marketplace is declared there). There is no CLI flag for it. `claude plugin marketplace update` only refreshes listings.

### Cited Findings
- `extraKnownMarketplaces` type: "object mapping a marketplace name to an object with a `source` object and an optional `autoUpdate` Boolean". "Set `"autoUpdate": true` alongside `source` to make Claude Code refresh that marketplace and update its installed plugins in the background after startup. When omitted ... third-party marketplaces default to `false`." — [Settings reference](https://code.claude.com/docs/en/settings-reference)
- Precedence for auto-update: (1) `autoUpdate` on the `extraKnownMarketplaces` entry in a settings file, (2) `autoUpdate` in `known_marketplaces.json`, written by the `/plugin` Marketplaces toggle, (3) the default (on for official Anthropic marketplaces, off for others). — [Plugin loading reference](https://code.claude.com/docs/en/plugins/loading.md)
- Auto-update runs in an interactive session, after the first message plus a random delay of up to 10 minutes. It shows `Plugin updated: <name> · Run /reload-plugins to apply`. — [Plugin loading reference](https://code.claude.com/docs/en/plugins/loading.md)
- `DISABLE_UPDATES=1`, `DISABLE_AUTOUPDATER=1` or `CLAUDE_CODE_DISABLE_NONESSENTIAL_TRAFFIC=1` turn the plugin auto-update pass off, unless `FORCE_AUTOUPDATE_PLUGINS=1` is also set. — [Plugin loading reference](https://code.claude.com/docs/en/plugins/loading.md)
- `claude plugin marketplace update` with no name "refreshes every marketplace's listing but leaves your installed plugins at their current versions". Use `claude plugin update <plugin>@<marketplace>` to update one plugin. — [Install and manage plugins](https://code.claude.com/docs/en/discover-plugins)
- The `marketplace add` flags are only `--scope`, `--sparse`, `--claudeai` and `--json`. There is no auto-update flag. — [Plugin CLI reference](https://code.claude.com/docs/en/plugins/cli-reference.md)
- Version detection: the manifest `version` comes first. "a manifest that pins `"version": "1.0.0"` keeps every user on the cached copy until its author changes the string". — [Plugin loading reference](https://code.claude.com/docs/en/plugins/loading.md)
- `enabledPlugins` alternative: `{"enabledPlugins": {"name@marketplace": true}}`. When settings declare a marketplace that `known_marketplaces.json` lacks, Claude Code clones it after session start, "then reloads plugins and downloads enabled plugins that aren't cached yet". It fetches a plugin with an external source only when user settings (or local, flag or managed settings) set it to `true`. — [Settings reference](https://code.claude.com/docs/en/settings-reference); [Plugin loading reference](https://code.claude.com/docs/en/plugins/loading.md)
- Exact JSON shape for ponytail with auto-update (follows the documented schema; this machine has the same entry minus `autoUpdate`):
  ```json
  {
    "extraKnownMarketplaces": {
      "ponytail": {
        "source": { "source": "github", "repo": "DietrichGebert/ponytail" },
        "autoUpdate": true
      }
    },
    "enabledPlugins": { "ponytail@ponytail": true }
  }
  ```
  — schema from [Settings reference](https://code.claude.com/docs/en/settings-reference)
- Local machine: `known_marketplaces.json` has `ponytail` with source `github` / `DietrichGebert/ponytail`, but no `autoUpdate` key. Settings have `extraKnownMarketplaces.ponytail` without `autoUpdate` and `enabledPlugins: {"ponytail@ponytail": true}`. So auto-update for ponytail is currently OFF on this machine (the third-party default). `installed_plugins.json` lists `ponytail@ponytail` at user scope, version 5.3.3. — local inspection

### Inferences
- Recommended script sequence:
  1. `claude plugin marketplace add DietrichGebert/ponytail`
  2. `claude plugin install ponytail@ponytail`
  3. Merge `autoUpdate: true` into settings, e.g. `jq '.extraKnownMarketplaces.ponytail.autoUpdate = true' ~/.claude/settings.json > tmp && mv tmp ~/.claude/settings.json`. The jq edit is idempotent.
  The settings-only route (write the JSON above, with no CLI commands) also works, but the plugin downloads only in the background after the first interactive session starts.
- Because ponytail pins `"version": "5.3.3"` in `plugin.json`, auto-update picks up new releases only when the author bumps the version string, not on every commit.
- Revert for auto-update: delete the `autoUpdate` key, or set it to `false`.

### Gaps
- The docs don't say whether `claude plugin marketplace add` keeps an `autoUpdate` key already present in settings when re-run, or overwrites the entry. Run the jq merge after the add to be safe.

## Q4. The "ponytail" plugin: repo, marketplace name, install identifier

### Takeaway
Repo: `github.com/DietrichGebert/ponytail` (MIT). Marketplace name: `ponytail`. Plugin: `ponytail`. Install ID: `ponytail@ponytail`. Commands: `claude plugin marketplace add DietrichGebert/ponytail` and `claude plugin install ponytail@ponytail`.

### Cited Findings
- The README gives `/plugin marketplace add DietrichGebert/ponytail` and then `/plugin install ponytail@ponytail`. Commands include `/ponytail [lite|full|ultra|off]`, `/ponytail-review`, `/ponytail-audit`, `/ponytail-debt`, `/ponytail-gain` and `/ponytail-help`. License: MIT. — [DietrichGebert/ponytail](https://github.com/DietrichGebert/ponytail)
- Local `.claude-plugin/marketplace.json` has `"name": "ponytail"` with one plugin, `"name": "ponytail"` and `"source": "./"`. `plugin.json` has version `5.3.3`, two hook files, and `userConfig` (`ledger`, default true, writes `~/.config/ponytail/band/<project>.csv`; an optional `webhookUrl`/`webhookToken`). — local read of `~/.claude/plugins/marketplaces/ponytail/` (mirrors [the repo](https://github.com/DietrichGebert/ponytail))
- Uninstall per the repo's INSTALL.md: the Claude Code row says `/plugin remove ponytail`. Files left outside the plugin folder: `~/.claude/.ponytail-active`, `~/.config/ponytail/config.json`, `~/.claude/ponytail-statusline.sh`, and possibly a `statusLine` entry in `~/.claude/settings.json`. "Run `node scripts/uninstall.js` to clean those up too. **Run it before the host remove command**". — [ponytail INSTALL.md](https://github.com/DietrichGebert/ponytail/blob/main/INSTALL.md)

### Inferences
- Scripted revert, in order:
  1. `node ~/.claude/plugins/marketplaces/ponytail/scripts/uninstall.js`. Path is inferred from the marketplace clone location; the cache copy is at `~/.claude/plugins/cache/ponytail/ponytail/<version>/`.
  2. `claude plugin uninstall ponytail@ponytail`
  3. `claude plugin marketplace remove ponytail`
  4. Optionally `rm -rf ~/.config/ponytail` to drop the band CSV ledger.

### Gaps
- I didn't run or read `scripts/uninstall.js`, so whether it needs Node and exactly what it removes is unconfirmed beyond the INSTALL.md description. Node is not part of a base macOS install.

## Q5. Proton Mail desktop app (Homebrew cask)

### Takeaway
The cask is `proton-mail`, version 1.16.1 as of 2026-12-05. It needs macOS 12 or later, installs `/Applications/Proton Mail.app`, and is flagged `auto_updates: true`: the app updates itself, and `brew upgrade` skips it unless you pass `--greedy`.

### Cited Findings
- Cask API: token `proton-mail`, version `1.16.1`, `auto_updates: true`, `depends_on: macos >= 12`. Artifact `Proton Mail.app` goes to `/Applications/Proton Mail.app`. The uninstall step deletes `/Applications/Proton Mail Uninstaller.app`. `zap` trashes `~/Library/Application Support/Proton Mail`, `~/Library/Caches/ch.protonmail.desktop`, `~/Library/Caches/ch.protonmail.desktop.ShipIt`, `~/Library/HTTPStorages/ch.protonmail.desktop`, `~/Library/Logs/Proton Mail`, `~/Library/Preferences/ch.protonmail.desktop.plist`, `~/Library/Saved Application State/ch.protonmail.desktop.savedState`, and the recent-documents sfl entry. — [formulae.brew.sh cask API: proton-mail](https://formulae.brew.sh/api/cask/proton-mail.json)

### Inferences
- Install: `brew install --cask proton-mail`. Check: `brew list --cask proton-mail >/dev/null 2>&1`. Revert: `brew uninstall --zap --cask proton-mail`.
- Proton Mail has a paid-tier requirement for the desktop app, but I did not confirm that here (see Gaps).

### Gaps
- I didn't verify whether the Proton Mail desktop app still requires a paid Proton plan in late 2026.

## Q6. Neovim and git via Homebrew

### Takeaway
`brew install neovim` (formula `neovim`, 0.12.7) and `brew install git` (formula `git`, 2.56.1). The Neovim user config is `~/.config/nvim/init.lua`, or `$XDG_CONFIG_HOME/nvim/init.lua`. Having both `init.lua` and `init.vim` is an error (E5422).

### Cited Findings
- Formula `neovim`, stable `0.12.7`, "Ambitious Vim-fork focused on extensibility and agility". Formula `git`, stable `2.56.1`, "Distributed revision control system". — [formulae.brew.sh API: neovim](https://formulae.brew.sh/api/formula/neovim.json), [git](https://formulae.brew.sh/api/formula/git.json)
- From Neovim's `starting.txt`: the config "can be Vimscript ("init.vim") or Lua ("init.lua"), but not both. *E5422*". Unix path: `~/.config/nvim/init.vim (or init.lua)`, or `$XDG_CONFIG_HOME/nvim/init.vim (or init.lua)`. Data is in `~/.local/share/nvim`, state in `~/.local/state/nvim`, cache in `~/.cache/nvim`. — [neovim runtime/doc/starting.txt](https://raw.githubusercontent.com/neovim/neovim/master/runtime/doc/starting.txt)
- Claude Code itself treats git as optional, but `claude plugin eval` and local-repo uploads need git 2.31+. — [Advanced setup](https://code.claude.com/docs/en/setup)

### Inferences
- Checks: `brew list neovim >/dev/null 2>&1` and `brew list git >/dev/null 2>&1`.
- Revert: `brew uninstall neovim git`, plus `rm -rf ~/.config/nvim ~/.local/share/nvim ~/.local/state/nvim ~/.cache/nvim` for a full Neovim cleanup.
- After `brew install git`, `/opt/homebrew/bin/git` shadows Apple's `/usr/bin/git` only if `/opt/homebrew/bin` comes first on PATH, which `brew shellenv` arranges.
- GitHub `owner/repo` marketplace adds clone with git, so git (Apple CLT or brew) must be present before running `claude plugin marketplace add`.

### Gaps
- I didn't confirm the Xcode Command Line Tools interaction on macOS 27. Calling `/usr/bin/git` without the CLT installed triggers the install prompt; Homebrew's own installer installs the CLT anyway.
