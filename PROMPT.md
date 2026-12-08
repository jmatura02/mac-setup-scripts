# Mac setup scripts

Build me the simplest possible set of shell scripts to set up a fresh Mac on macOS 27, hosted in a git repo I own.

## Rules
- Write it as simply as possible.
- Fewer lines of code and simpler is always better.
- Use brew for everything it can install.
- Guard every step so re-running is safe.
- Log every step as `YYYY-MM-DD HH:MM:SS INFO|ERROR message` in local time.
- Keep status messages dead simple.
- Research anything you're unsure of for macOS 27 before writing it.
- If a setting needs MDM or SIP disabled, skip it and list it in the README.
- Don't hack around macOS limits.

## Step 1: Bootstrap asks for a git repo
- `bootstrap.sh` prompts for my git repo on first run.
- Accept a local path (for testing now) or a URL (later), `git clone` handles both.
- Save it locally so `refresh.sh` can pull from it.
- Switching to a URL later is just `git remote set-url origin <url>`.
- Clone the repo, then tell me which script to run next.

## Step 2: macOS settings
- Keep every setting in one list so setup and cleanup share it.
- Skip or pre-configure OOBE (setup assistant) screens where possible.
- Disable ALL iCloud sign-in prompts, including in System Settings.
- Remove the "sign in to iCloud" badge on the System Settings icon.
- Stop iMessage, FaceTime, and others from nagging me to sign in.
- Disable Location Services.
- Disable notifications for every app.
- If notifications can only be disabled after apps are installed, do it last.
- Disable mouse acceleration.
- Move the Dock to the right side.
- Make Dock hide and show instant with no animation.
- Privacy: diagnostics, personalised ads, Spotlight web results, Siri, Apple Intelligence, Handoff, Universal Control, iPhone Mirroring, AirDrop and AirPlay receiver off. Firewall and stealth mode on, password right after sleep, app permissions reset.
- Only keep a setting if a test shows it took effect.

## Step 3: Install apps
- Install Homebrew.
- Install git with brew (plain CLI git, Claude needs it for plugin clones).
- Install Brave.
- Set Brave as the default browser (one macOS confirm click is fine).
- Install Brave extensions with a Brave policy plist (ExtensionInstallForcelist).
- Extensions: Proton VPN, AdGuard, Privacy Badger, Decentraleyes, Cookie AutoDelete.
- Brave settings: Rewards, Wallet, VPN, News and all AI off. Tor windows stay on.
- Install Claude Code.
- Install the ponytail Claude plugin with auto-update on.
- Install Proton Mail.
- Install Discord.
- Install nvim.

## Step 4: Config files
- Store my nvim config and other dotfiles in the repo.
- Copy them into place, replacing whatever is there.

## Step 5: The scripts
- `bootstrap.sh`: curl one-liner that asks for my repo, clones it, and stops.
- `cleanup.sh`: puts the Mac back to stock for testing.
- `setup.sh`: runs `cleanup.sh`, installs apps, then runs `refresh.sh`.
- `refresh.sh`: pulls the repo and re-applies settings and configs without reinstalling apps.

## Step 6: Cleanup details
- Only remove apps on my install list (e.g. a Brave I installed by hand).
- Leave every other app alone.
- Print what will be removed and ask y/N before deleting.
- Uninstall brew-installed apps from my list too.
- Reset every setting in the settings list with `defaults delete`.
- No separate change-tracking log, the settings list is the record.

## Done when
- I've tested it in a macOS VM (UTM or tart) first.
- `bootstrap.sh` clones my repo on a fresh Mac.
- `setup.sh` removes my hand-installed copies, then runs start to finish with no errors.
- `refresh.sh` restores my settings after I change them by hand.
- `cleanup.sh` puts the Mac back to stock and `setup.sh` works again after.
