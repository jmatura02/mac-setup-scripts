# Bootstrapping a fresh Mac with shell scripts on macOS 27: curl bootstrap, git, Homebrew, cleanup

Verification basis: "Local test" below means a command I ran on 2026-12-05 on the research machine: macOS 27.2.1 (sw_vers BuildVersion 26B131), arm64, Homebrew 7.0.19, Apple git 2.54.0 (Apple Git-157). The Homebrew installer source was downloaded from `https://raw.githubusercontent.com/Homebrew/install/HEAD/install.sh` on the same date and read directly. Line numbers refer to that copy.

## 1. `curl -fsSL <url> | bash`: interactive prompts, nesting the Homebrew installer, sudo/admin

### Takeaway
When a script is piped into bash, its stdin is the script itself. Any `read`, or any child process that reads stdin, will eat the rest of the script. So prompts must use `read ... </dev/tty`, and children such as the Homebrew installer should get `</dev/null` (with `NONINTERACTIVE=1`) or `</dev/tty`. Homebrew's installer detects a non-TTY stdin by itself and switches to non-interactive mode. In that mode it uses `sudo -n`, so the outer script should run `sudo -v` first so the password is already cached. The installer no longer hard-requires an admin account, but it does need sudo to create `/opt/homebrew`.

### Cited Findings
- The installer switches to non-interactive mode on its own if `$CI` is set or stdin is not a TTY. The code is `elif [[ ! -t 0 ]] ... warn 'Running in non-interactive mode because \`stdin\` is not a TTY.'; NONINTERACTIVE=1` (install.sh lines 131-152). — [Homebrew install.sh](https://raw.githubusercontent.com/Homebrew/install/HEAD/install.sh)
- **New/changed:** you can now set an `INTERACTIVE` env var to force interactive mode when stdin is not a TTY ("Running in interactive mode despite \`stdin\` not being a TTY because \`$INTERACTIVE\` is set"). Setting both `INTERACTIVE` and `NONINTERACTIVE` aborts, and `INTERACTIVE` combined with `CI` also aborts (lines 23-34, 143-148). — [Homebrew install.sh](https://raw.githubusercontent.com/Homebrew/install/HEAD/install.sh)
- The usage text is `Usage: [NONINTERACTIVE=1] [CI=1] install.sh [options]`, and the options are `-p/--path=PATH` ("no longer than the default") and `-h`. — [Homebrew install.sh](https://raw.githubusercontent.com/Homebrew/install/HEAD/install.sh)
- The official docs say: "If you want a non-interactive run of the Homebrew installer that doesn't prompt for passwords (e.g. in automation scripts), prepend `NONINTERACTIVE=1` to the installation command." — [docs.brew.sh Installation](https://docs.brew.sh/Installation)
- The installer's own prompts read stdin, not /dev/tty. `getc()` runs `IFS='' read -r -n 1 -d ''` after `stty raw -echo`. `wait_for_user` ("Press RETURN/ENTER to continue or any other key to abort") runs only when `NONINTERACTIVE` is unset (lines 403-430, 842-846). — [Homebrew install.sh](https://raw.githubusercontent.com/Homebrew/install/HEAD/install.sh)
- How sudo is handled:
  - In non-interactive mode, `have_sudo_access()` adds `-n` (no password prompt). With `SUDO_ASKPASS` set it adds `-A` instead.
  - It probes with `sudo -n -k -l` and then `sudo [-n] -l mkdir`.
  - It sets `HOMEBREW_NO_SUDO=1` on messages such as "is not in the sudoers file".
  - `execute_sudo` first tries the command without sudo and uses sudo only if that fails (lines 286-400).
  — [Homebrew install.sh](https://raw.githubusercontent.com/Homebrew/install/HEAD/install.sh)
- **Changed from older installers:** no `abort` in the current installer mentions "Administrator". The old "Need sudo access on macOS (e.g. the user $USER needs to be an Administrator)!" abort is gone. If the user is not in the `admin` group, the installer uses their primary group, and for `staff` it applies `go-w`/`umask go-w` (lines 188-199). The only remaining permission abort is `Insufficient permissions to install Homebrew to "${HOMEBREW_PREFIX}".` — [Homebrew install.sh](https://raw.githubusercontent.com/Homebrew/install/HEAD/install.sh); [docs.brew.sh Installation](https://docs.brew.sh/Installation) ("Homebrew can be installed for a non-admin account.")
- The installer still refuses to run as root (`abort "Don't run this as root!"`), except inside Docker (`/.dockerenv`). — [Homebrew install.sh](https://raw.githubusercontent.com/Homebrew/install/HEAD/install.sh)
- **Changed:** on macOS the installer now aborts on Intel with `"Homebrew on macOS is only supported on Apple Silicon processors!"`. The docs call Intel "Tier 3". The supported macOS range in the script is `MACOS_OLDEST_SUPPORTED="15.0"` to `MACOS_NEWEST_UNSUPPORTED="28.0"`, so macOS 27 is in range. Versions outside the range only print a warning. — [Homebrew install.sh](https://raw.githubusercontent.com/Homebrew/install/HEAD/install.sh); [docs.brew.sh Installation](https://docs.brew.sh/Installation)
- Local test showing the stdin hazard:
  - `printf 'echo first\nhead -c 5 >/dev/null\necho second\necho third\n' | bash` printed only `first`. The child `head` swallowed the rest of the piped script.
  - Inside a piped script, `[ -t 0 ]` is false.
  — Local test (macOS 27.2.1)

### Inferences
- Simplest robust bootstrap skeleton, fewest lines:
  ```bash
  #!/bin/bash
  set -euo pipefail
  main() {
    read -r -p "Proceed? [y/N] " ans </dev/tty      # prompt works even under curl|bash
    sudo -v                                         # sudo reads the password from the tty itself; caches creds
    command -v brew >/dev/null || [ -x /opt/homebrew/bin/brew ] ||
      NONINTERACTIVE=1 /bin/bash -c "$(curl -fsSL https://raw.githubusercontent.com/Homebrew/install/HEAD/install.sh)" </dev/null
    eval "$(/opt/homebrew/bin/brew shellenv)"
    ...
  }
  main "$@"   # wrap in a function so bash parses the whole script before running anything (guards against truncated downloads and stdin theft)
  ```
- Alternative with fewer moving parts: `/bin/bash -c "$(curl -fsSL .../install.sh)" </dev/tty`. This gives the installer a real TTY, so it behaves exactly as it does when run by hand: it shows the RETURN prompt and asks for the sudo password itself. It needs no `sudo -v`, but it is not unattended.
- `NONINTERACTIVE=1` with `</dev/null` and no cached sudo credentials:
  - The `sudo -n` checks fail. `execute_sudo` falls back to running commands without sudo, which fails on root-owned `/opt`.
  - The likely result is an abort ("Insufficient permissions ..." or "Failed during: ... mkdir"), or a CLT install that fails with only a warning.
  - So `sudo -v` before the installer is required for the unattended path.
- sudo's credential cache on macOS is per terminal session by default (sudoers `timestamp_type=tty`), and that session is the controlling terminal, not stdin. So `sudo -v` in the outer script should also cover the nested installer, even though its stdin is `/dev/null`. I did not run this end to end on a fresh VM.
- The CLT install through `softwareupdate` can take more than 5 minutes, which is the default sudo timeout. If the installer runs `sudo -n` again after the cache expires, it fails. Common mitigation: a keep-alive loop in the background, `while sudo -n true; do sleep 50; done 2>/dev/null &`. This is not verified as necessary on macOS 27.
- The user still needs to be an admin, or otherwise listed in sudoers, unless an admin has already created `/opt/homebrew` and handed it to that user. In practice, "needs admin" is still the right rule for a personal Mac.

### Gaps
- I did not run an end-to-end test of `curl | bash` plus nested `NONINTERACTIVE=1` on a fresh macOS 27 VM, so I could not confirm that the cached sudo timestamp carries into the `</dev/null` child.

## 2. Fresh macOS 27 without CLT: what `/usr/bin/git` does, whether Homebrew installs CLT, recommended order, clone semantics

### Takeaway
On a Mac without CLT, `/usr/bin/git` is a shim. It prints "xcode-select: note: No developer tools were found, requesting install" and opens a GUI dialog; it does not run git. Homebrew's installer installs CLT headlessly through `softwareupdate -i` (with sudo) before it checks for git. So the cleanest order is: install Homebrew, then `git clone`. `git clone` accepts both plain local paths and URLs. A plain local path uses hardlinks; `file://` forces the normal pack transport.

### Cited Findings
- On a clean Mac, the first `git` run prints `xcode-select: note: No developer tools were found, requesting install` and pops the CLT install dialog. Over SSH with no GUI session, the dialog cannot appear and the command errors. — [mac.install.guide](https://mac.install.guide/commandlinetools/9); [Apple: Installing the command line tools](https://developer.apple.com/documentation/xcode/installing-the-command-line-tools.md) (Apple doc found via search, not fetched in full)
- How the installer handles CLT:
  - `should_install_command_line_tools` is true when the CLT git file is missing and sudo access is available.
  - The installer creates `/tmp/.com.apple.dt.CommandLineTools.installondemand.in-progress` with sudo and parses the newest "Command Line Tools" label from `softwareupdate -l`.
  - It then runs `sudo softwareupdate -i "<label>"` and `sudo xcode-select --switch /Library/Developer/CommandLineTools` (lines 924-946).
  — [Homebrew install.sh](https://raw.githubusercontent.com/Homebrew/install/HEAD/install.sh)
- Fallback: "Headless install may have failed, so fallback to original 'xcode-select' method". This runs only `if should_install_command_line_tools && test -t 0`, using `xcode-select --install`, "Press any key when the installation has completed", and `getc`. If CLT installation fails, the installer only warns: "Command Line Tools installation failed. Continuing Homebrew installation." — [Homebrew install.sh](https://raw.githubusercontent.com/Homebrew/install/HEAD/install.sh)
- Order inside the installer: CLT install, then the Xcode license check, then git lookup and `test_git` (`REQUIRED_GIT_VERSION=2.7.0`, abort "A usable Git is required to install Homebrew. Install Git, Xcode or the Xcode Command Line Tools."), then curl, then git fetch of Homebrew/brew. — [Homebrew install.sh](https://raw.githubusercontent.com/Homebrew/install/HEAD/install.sh)
- The installation docs list CLT as needed "When building formulae from source". The installer itself still installs CLT on macOS. — [docs.brew.sh Installation](https://docs.brew.sh/Installation)
- Local test of `git clone`:
  - `git clone src c1` (plain path) worked, with origin set to the plain path. Its `.git/objects/pack` was empty, which means objects were hardlinked or copied (the local optimization).
  - `git clone file:///…/src c2` worked, with origin `file:///…`. It produced a packfile, which is the normal transport.
  - `git remote set-url origin https://github.com/example/repo.git` changed both fetch and push URLs.
  — Local test (git 2.54.0)

### Inferences
- Recommended order: (1) `sudo -v`; (2) install Homebrew non-interactively, which installs CLT and so makes `/usr/bin/git` real; (3) `git clone "$SRC" "$DEST"`, where `$SRC` is a local path or URL; (4) later, `git -C "$DEST" remote set-url origin <url>`.
- With `NONINTERACTIVE=1 ... </dev/null` the GUI fallback is skipped because `test -t 0` is false. If `softwareupdate` finds no CLT label (offline, or Apple's catalog lagging a new OS), CLT is never installed. The installer then aborts at the git check (no usable git) unless git is present.
- A defensive check after installation: `xcode-select -p >/dev/null 2>&1 || { echo "CLT missing; run xcode-select --install"; exit 1; }`.
- Never call `git` to test for git on a fresh Mac. `command -v git` always succeeds because the shim exists. Use `xcode-select -p` instead.
- Caveats for local-path clones:
  - A plain path hardlinks objects when the source is on the same filesystem. This is fine for a bootstrap.
  - `file://` or `--no-local` gives a clean, independent copy.
  - A path to a non-bare repo clones its checked-out branch.
  - USB/APFS paths with spaces need quoting.

### Gaps
- I did not verify the `/usr/bin/git` shim message on macOS 27 specifically. The research machine already has CLT at `/Library/Developer/CommandLineTools`. The cited behavior is long-standing and confirmed in sources for older releases.
- I found no source on whether `softwareupdate -l` lists CLT immediately on day-one macOS 27 installs.

## 3. Homebrew on Apple Silicon: prefix, shellenv, persisting in ~/.zprofile, idempotent detection

### Takeaway
The prefix is `/opt/homebrew`. Persist `eval "$(/opt/homebrew/bin/brew shellenv)"` in `~/.zprofile`, using a grep guard. The installer itself now prints `brew shellenv zsh` (with the shell name) and checks for an existing line using a regex. In scripts, test `[ -x /opt/homebrew/bin/brew ]` rather than `command -v brew`, because PATH is not set yet in a fresh shell.

### Cited Findings
- `HOMEBREW_PREFIX_DEFAULT="/opt/homebrew"` on macOS. — [Homebrew install.sh](https://raw.githubusercontent.com/Homebrew/install/HEAD/install.sh); [docs.brew.sh Installation](https://docs.brew.sh/Installation)
- What the installer prints at the end:
  - For zsh on macOS it uses `shell_rcfile="${ZDOTDIR:-"${HOME}"}/.zprofile"`.
  - **Changed:** the shellenv suffix is the shell name (`shellenv_suffix=" zsh"` or `" bash"`).
  - If `grep -qs "eval \"\$(${HOMEBREW_PREFIX}/bin/brew shellenv[^\"]*)\"" "${shell_rcfile}"` finds no existing line, it prints: `echo >> ~/.zprofile`, `echo 'eval "$(/opt/homebrew/bin/brew shellenv zsh)"' >> ~/.zprofile`, `eval "$(/opt/homebrew/bin/brew shellenv zsh)"` (lines 1170-1215).
  - It only prints these lines; it does not write the file.
  — [Homebrew install.sh](https://raw.githubusercontent.com/Homebrew/install/HEAD/install.sh)
- `brew shellenv` prints export statements for PATH/MANPATH/INFOPATH and HOMEBREW_PREFIX/CELLAR/REPOSITORY. It "produces no output when Homebrew's bin and sbin directories are first and second respectively in your $PATH", so it is idempotent to re-eval. Supported shells: bash, csh, fish, pwsh, sh, tcsh, zsh. — [docs.brew.sh Manpage](https://docs.brew.sh/Manpage)
- For cross-platform dotfiles, the Tips doc suggests `command -v brew && eval "$(brew shellenv)"`. — [docs.brew.sh Tips and Tricks](https://docs.brew.sh/Tips-and-Tricks)

### Inferences
- Minimal, idempotent persistence (2 lines):
  ```bash
  line='eval "$(/opt/homebrew/bin/brew shellenv)"'
  grep -qsF "$line" ~/.zprofile || echo "$line" >> ~/.zprofile
  ```
  Plain `brew shellenv` without the `zsh` argument still works, because brew detects the shell. The grep in the installer matches either form.
- In the bootstrap script itself, run `eval "$(/opt/homebrew/bin/brew shellenv)"` right after installation. The current process has no PATH entry yet.
- Idempotent check: `[ -x /opt/homebrew/bin/brew ]` is more reliable than `command -v brew` in a fresh, non-login script.

### Gaps
- None material.

## 4. `brew install git`: brew git vs Apple git, PATH order

### Takeaway
After shellenv, `/opt/homebrew/bin` comes before `/usr/bin`, so a brew-installed `git` wins over Apple's. For a bootstrap, installing brew git is optional, because Apple git from CLT works and Homebrew itself needs CLT git.

### Cited Findings
- Local test: `which -a git` gives `/usr/bin/git` first, then `/opt/homebrew/bin/git`, in this non-login tool shell where brew shellenv had not been prepended. `git --version` gives `git version 2.54.0 (Apple Git-157)`. This shows ordering depends entirely on PATH. — Local test
- shellenv puts Homebrew's `bin` and `sbin` first and second in PATH. — [docs.brew.sh Manpage](https://docs.brew.sh/Manpage)

### Inferences
- In a login zsh with the `.zprofile` line, `git` resolves to `/opt/homebrew/bin/git`. Scripts that run before shellenv get `/usr/bin/git`. To be deterministic, call `/usr/bin/git` (bootstrap) or run `eval "$(brew shellenv)"` first.
- Skip `brew "git"` unless a newer git is actually needed. That is one less thing to install.

### Gaps
- None material.

## 5. `brew bundle` / Brewfile: idempotent install, cleanup, uninstall of listed items, syntax

### Takeaway
`brew bundle --file=Brewfile` is the simplest idempotent installer. It installs what is missing and, by default, upgrades what is outdated. There is no "uninstall what's listed" command. Removal works the other way round: `brew bundle cleanup --force [--zap]` uninstalls everything not in the Brewfile. To uninstall specific items, use plain `brew uninstall [--cask --zap]`, or keep a second "remove" list.

### Cited Findings
- `install` (the default): "Install and upgrade (by default) all dependencies from the Brewfile." `--no-upgrade` (or `HOMEBREW_BUNDLE_NO_UPGRADE`) skips `brew upgrade`. `--force` means "Run with --force/--overwrite". — [docs.brew.sh Manpage](https://docs.brew.sh/Manpage)
- `cleanup`: "Uninstall all dependencies not present in the Brewfile." Without `--force` it only prompts or lists. **New:** `-f/--force` also "reset[s] Homebrew's global trust store to the Brewfile values". `--zap` uses zap instead of uninstall for casks. `install --force-cleanup` performs cleanup after install without asking. — [docs.brew.sh Manpage](https://docs.brew.sh/Manpage); [docs.brew.sh Brew Bundle and Brewfile](https://docs.brew.sh/Brew-Bundle-and-Brewfile)
- `brew bundle remove <name>` only removes entries from the Brewfile; it does not uninstall. `check` reports whether an install would do anything (`check --verbose` lists what is missing). Other subcommands: `add`, `dump`, `list`, `exec`, `sh`, `env`, `edit`. `--file` reads or writes a given Brewfile (`--file=-` for stdin). `--global` uses `~/.Brewfile` or the XDG path. — Local `brew bundle --help` (Homebrew 7.0.19); [docs.brew.sh Manpage](https://docs.brew.sh/Manpage)
- **Changed:** Bundle now also covers Go, Cargo, uv tools, Flatpak (Linux only), WinGet, Krew and npm packages, in addition to brew, cask, mas and vscode. — Local `brew bundle --help`
- "Install is idempotent. If a package is already installed, the command is a no-op." — [docs.brew.sh Brew Bundle and Brewfile](https://docs.brew.sh/Brew-Bundle-and-Brewfile)
- Brewfile syntax examples from the docs:
  ```ruby
  tap "apple/apple"
  cask_args appdir: "~/Applications", require_sha: true
  brew "ruby"
  brew "postgresql@16", restart_service: true      # or :changed / :always
  brew "denji/nginx/nginx-full", link: :overwrite, args: ["with-rmtp"], restart_service: :always
  cask "firefox"
  cask "opera", greedy: true                        # upgrade auto-updating casks too
  mas "Refined GitHub", id: 1519867270
  vscode "editorconfig.editorconfig"
  ```
  — [docs.brew.sh Brew Bundle and Brewfile](https://docs.brew.sh/Brew-Bundle-and-Brewfile)

### Inferences
- Fewest-lines installer: `brew bundle --file="$DIR/Brewfile"`. Add `--no-upgrade` for faster, more predictable reruns.
- `brew bundle cleanup --force` is dangerous on a machine with hand-added packages. It removes everything not listed. Use it only if the Brewfile is meant to be the complete truth.
- For "uninstall these specific apps" semantics, a shell loop is simplest: `for c in $REMOVE; do brew list --cask "$c" &>/dev/null && brew uninstall --cask --zap "$c"; done`.
- `no_quarantine: true` in `cask_args` (and the `--no-quarantine` flag) should be avoided. It does not appear in current `brew install --help` or the Manpage install options (see section 7).

### Gaps
- The full list of `cask_args` keys was not enumerated in the docs page fetched.

## 6. `brew uninstall --cask --zap <cask>`: semantics

### Takeaway
`--zap` uninstalls the app and then removes the extra files listed in the cask's `zap` stanza (prefs, caches, Application Support and so on). Most of these are user-level `trash`/`rmdir` paths, so no sudo is needed for typical apps. If the cask is not installed, uninstall fails unless you add `--force` ("Uninstall even if cask is not installed").

### Cited Findings
- `brew uninstall --zap`: "Remove all files associated with a cask. May remove files which are shared between applications." `--force`: "Uninstall even if cask is not installed, overwrite existing files and ignore errors when removing files." — [docs.brew.sh Manpage](https://docs.brew.sh/Manpage); local `brew uninstall --help` (Homebrew 7.0.19)
- Example: the zap stanza of the `brave-browser` cask (local `brew info --cask --json=v2 brave-browser`):
  - `trash`: `~/Library/Application Support/BraveSoftware/Brave-Browser`, `~/Library/Caches/BraveSoftware/Brave-Browser`, `~/Library/Caches/com.brave.Browser`, `~/Library/HTTPStorages/com.brave.Browser`, `~/Library/Preferences/com.brave.Browser.plist`, `~/Library/Saved Application State/com.brave.Browser.savedState`
  - `rmdir`: the two `BraveSoftware` parent directories
  - The app artifact is `/Applications/Brave Browser.app`.
  — Local test
- Some casks and system services still need elevated privileges. — [docs.brew.sh Installation](https://docs.brew.sh/Installation)

### Inferences
- Zap only removes what the cask author listed. Brave's stanza has only user-level paths, so no sudo. Casks with `pkgutil`, `launchctl` or `/Library/...` entries will prompt for sudo; run `sudo -v` first.
- `trash` means items go to the user's Trash rather than being deleted outright.
- Idempotent pattern: `brew list --cask X &>/dev/null && brew uninstall --cask --zap X`. Or use `brew uninstall --cask --zap --force X` to tolerate not-installed. I did not run this myself (see Gaps).

### Gaps
- I did not test the exact exit code and message when uninstalling a cask that is not installed. The test command was blocked in the research environment. Expect a non-zero exit with "Cask 'X' is not installed" without `--force`, based on the documented `--force` semantics.

## 7. A hand-installed app in /Applications blocking `brew install --cask`

### Takeaway
`--adopt` exists in current Homebrew. It makes the cask take ownership of an existing app at the target path if the app is "identical to those being installed". `--force` overwrites instead. The two cannot be combined. The simplest reliable approach is to remove the hand-installed copy first, then install.

### Cited Findings
- `brew install --adopt`: "Adopt existing artifacts in the destination that are identical to those being installed. Cannot be combined with --force." — [docs.brew.sh Manpage](https://docs.brew.sh/Manpage); local `brew install --help` (7.0.19)
- `brew install --force` for casks: "When installing casks, overwrite existing files" (binaries and symlinks are excluded unless they originally came from the same cask). — [docs.brew.sh Manpage](https://docs.brew.sh/Manpage)
- The Tips doc example is `brew install --cask --adopt textmate`, with output `==> Adopting existing App at '/Applications/TextMate.app'`. The doc gives no caveat about version mismatch. — [docs.brew.sh Tips and Tricks](https://docs.brew.sh/Tips-and-Tricks)
- The "It seems there is already an App at ..." error appears when the target app path already exists, including after an aborted cask install. — [Homebrew Discussion #4758](https://github.com/orgs/Homebrew/discussions/4758)
- `--no-quarantine` is not listed in the Manpage's `install` options or in local `brew install --help` (7.0.19). — [docs.brew.sh Manpage](https://docs.brew.sh/Manpage); local test

### Inferences
- "Identical" in practice means a version check. If the hand-installed app has a different version from the cask (common, because apps auto-update), `--adopt` may refuse. So `--adopt` is unreliable for apps like Brave that update themselves.
- Simplest deterministic approach, 2 lines per app:
  ```bash
  app="/Applications/Brave Browser.app"
  if [ -d "$app" ] && ! brew list --cask brave-browser &>/dev/null; then rm -rf "$app" || sudo rm -rf "$app"; fi
  brew install --cask brave-browser
  ```
  `--force` would also work, overwriting in one line: `brew install --cask --force brave-browser`. Removing first is more explicit and avoids leftover state.
- Apps installed from the App Store or by an admin may be root-owned, which is why the `sudo rm -rf` fallback is there. User data in `~/Library` is kept because only the .app bundle is removed.

### Gaps
- I could not confirm exactly what `--adopt` does when versions differ (refuse vs adopt anyway). The docs say only "identical".
- I could not confirm the history of `--no-quarantine` (its deprecation/removal release and the related Gatekeeper policy for casks) from a primary source this session. It is only absent from current help and docs.

## 8. `defaults delete` semantics, cache refresh, -currentHost, sudo domains

### Takeaway
`defaults delete` exits with 1 when the key or domain is missing (with "Defaults have not been changed."), and 0 on success. Idempotent scripts should use `defaults delete dom key 2>/dev/null || true`. After writes, restart the affected app (`killall Dock`, `killall Finder`, `killall SystemUIServer`). `cfprefsd` normally does not need to be killed when you go through `defaults`.

### Cited Findings
- Local test (macOS 27.2.1):
  - `defaults read` on a missing domain: "Error: Domain ... not found." Exit 1.
  - `defaults delete` on a missing domain: "Error: Domain ... not found. Defaults have not been changed." Exit 1.
  - `defaults delete` on an existing key: exit 0.
  - Deleting the same key again: "Could not find key 'k' in domain ..." Exit 1.
  - `defaults delete <domain>` on an already-empty or removed domain: exit 1.
  — Local test
- `-currentHost` domains live in `~/Library/Preferences/ByHost/<domain>.<hardware-UUID>.plist`. Local `ls` showed files like `com.apple.AMPLibraryAgent.5483D315-....plist`. `defaults -currentHost read -g` works. — Local test
- `date '+%Y-%m-%d %H:%M:%S'` gives `2026-12-05 15:53:07` (local time zone). — Local test

### Inferences
- Use `-currentHost` for per-host prefs such as some menu bar/Control Center and screensaver settings. Without it, writes go to the wrong plist and silently have no effect.
- System-wide prefs in `/Library/Preferences/<domain>.plist` need `sudo defaults write /Library/Preferences/<domain> key value`. A full path written without `.plist` is treated as a file domain.
- `killall cfprefsd` is only needed if plist files were edited directly (with `plutil`/PlistBuddy or by copying). The `defaults` tool goes through cfprefsd, so its cache stays consistent.

### Gaps
- I found no Apple primary documentation this session for cfprefsd or killall guidance. The guidance above is common practice, not verified against an Apple doc.

## 9. Testing in a macOS VM: tart and UTM, macOS 26/27 guests, limitations

### Takeaway
Tart is the simplest way to script disposable macOS VMs: `tart clone` a prebuilt image, then `tart run`. **Changed:** the Tart repo is now at `github.com/openai/tart` and installs with `brew install openai/tools/tart`. The images are still published at `ghcr.io/cirruslabs/macos-<name>-{vanilla,base,xcode}`. The docs list images up to macOS 26 Tahoe. I found no official macOS 27 image. For 27, build from IPSW with `tart create --from-ipsw=latest`. UTM 5.0.9 is available as a cask.

### Cited Findings
- Tart install: `brew install openai/tools/tart`. The README is served from github.com/openai/tart and tagged "fair-source". Example: `tart clone ghcr.io/cirruslabs/macos-tahoe-base:latest tahoe-base` ("will download a 25 GB image"). Host requirement: Apple Silicon, macOS 13.0 or later. — [github.com/cirruslabs/tart (served as openai/tart)](https://github.com/cirruslabs/tart); [tart.run Quick Start](https://tart.run/quick-start/)
- Images: the quick start lists macOS 26 (Tahoe), 15, 14, 13 and 12, each with `vanilla`, `base` and `xcode` variants. For example, `ghcr.io/cirruslabs/macos-tahoe-vanilla:latest` follows the documented `macos-<release>-vanilla` pattern. macOS 27 is mentioned only as a host requirement for stacked disks. Default credentials are `admin`/`admin` (GUI and SSH). To build from an IPSW: `tart create --from-ipsw=latest tahoe-vanilla`, then finish Setup Assistant manually. — [tart.run Quick Start](https://tart.run/quick-start/)
- Local: `brew info --cask utm` gives `utm (UTM): 5.0.9-2`. Tart is not in homebrew/core (`brew search tart` did not show it). — Local test
- Apple Account and iCloud in VMs:
  - Supported only with a macOS 15 or later host and guest on Apple silicon. VMs upgraded from older guests cannot sign in.
  - iCloud Backup is unavailable in VMs.
  - Mac App Store sign-in inside a VM is still reported as unsupported (Parallels). Reports for macOS 26 guests are mixed.
  — [Apple Support: Use iCloud on a virtual machine](https://support.apple.com/en-nz/120468); [Apple dev docs: Using iCloud with macOS VMs](https://developer.apple.com/tutorials/data/documentation/virtualization/using-icloud-with-macos-virtual-machines.md); [Parallels docs](https://docs.parallels.com/landing/pdfm-ug/parallels-desktop-for-mac-26-users-guide/advanced-topics/using-other-operating-systems-on-your-mac/running-macos-virtual-machines/signing-into-apple-account-on-macos-virtual-machines); [Apple Dev Forums 787500](https://developer.apple.com/forums/thread/787500)

### Inferences
- To test a bootstrap script:
  1. `tart clone ghcr.io/cirruslabs/macos-tahoe-vanilla:latest t`
  2. `tart run t &`
  3. `ssh admin@$(tart ip t)`, then run the curl one-liner.
  4. Discard the VM with `tart delete t`.
- The vanilla image has no CLT or brew, which is ideal for testing the CLT path. The `base` image already includes brew, so it would mask bootstrap bugs.
- Over SSH there is no GUI session for the `xcode-select --install` fallback. This makes it a good test that the headless `softwareupdate` path works.
- For macOS 27 guests, use `tart create --from-ipsw=latest` (it needs a macOS 27 host to run a 27 guest) or UTM.
- `mas` / App Store entries in a Brewfile will likely fail in VMs. Exclude them from VM tests, for example with `HOMEBREW_BUNDLE_MAS_SKIP`.
- Apple's macOS licence allows at most 2 macOS VMs per Mac. This is commonly cited and enforced by Virtualization.framework, but I did not confirm it from a fetched source this session.

### Gaps
- No confirmed macOS 27 prebuilt tart image (`macos-<27 codename>-vanilla`). I could not determine the macOS 27 codename or image tag.
- I did not verify UTM's macOS 27 guest support or the 2-VM limit from primary sources.
- The cirruslabs-to-openai move of Tart is inferred from the repo being served at openai/tart and the new tap. I found no announcement.
