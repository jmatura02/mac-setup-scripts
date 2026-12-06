# mac-setup

Set up a fresh Mac on macOS 27 (Apple Silicon). The research behind it is in `reports/`.

## Use

```sh
curl -fsSL https://raw.githubusercontent.com/jmatura02/mac-setup-scripts/main/bootstrap.sh | bash
~/mac-setup/setup.sh     # cleanup, install apps, then refresh
~/mac-setup/refresh.sh   # pull and re-apply settings and dotfiles, installs nothing
~/mac-setup/cleanup.sh   # remove listed apps (asks y/N), reset the settings list
./test.sh                # self-check of the settings list, changes nothing
```

When bootstrap asks for the repo, enter `https://github.com/jmatura02/mac-setup-scripts.git`. It clones to `~/mac-setup`. A local path also works, for testing. To switch an existing clone to another repo: `git -C ~/mac-setup remote set-url origin <url>`.

- **Lists:** apps, casks and the settings list are all in `lib.sh`.
- **Dotfiles:** everything in `dotfiles/` is copied into `~`, overwriting files of the same name. That includes `~/.claude/settings.json`, `~/.zprofile` and `~/.config/nvim`.

## Clicks you still make

- Give your terminal Full Disk Access (System Settings > Privacy & Security) before `cleanup.sh` or `setup.sh`, then reopen it. macOS 27 protects app data (`com.apple.macl`), so without it `brew --zap` can't remove Brave's profile even with sudo. Cleanup checks for this before it asks y/N.
- Install the Brave profile: the first `refresh.sh` opens it, then click Install in System Settings > General > Device Management. After `brave.mobileconfig` changes, run `open ~/mac-setup/brave.mobileconfig` and install it again (it replaces the old one).
- Confirm Brave as the default browser. macOS 27 shows the dialog twice (defaultbrowser issue #36).
- Log out and back in so the mouse acceleration change takes effect.
- Open `claude` once. It installs ponytail from `~/.claude/settings.json`, with auto-update on.
- Enter your sudo password.

## Skipped (needs MDM, or is not scriptable on macOS 27)

- **Notifications off for every app:** `com.apple.ncprefs` is gone on macOS 27, and the data is now in a protected container. Only the MDM `com.apple.notificationsettings` payload can do this, so turn them off by hand in System Settings > Notifications.
- **Messages, FaceTime, App Store, Music, Game Center and Find My sign-in nags:** only MDM restrictions control these.
- **Apple Account sign-in banner and badge:** only MDM can prevent them. `refresh.sh` clears the System Settings badge (`AttentionPrefBundleIDs`), but macOS can bring it back. Disabling `followupd` would be a hack and breaks iCloud and AirDrop.
- **Setup Assistant screens:** `refresh.sh` writes the `DidSee*` and `LastSeen*` keys and clears `MiniBuddyLaunch`. This is best effort, and the stamps go stale after each macOS update, so re-run refresh after updating. Only MDM (`SkipSetupItems`) reliably skips these screens:
  - Welcome to macOS (OSShowcase)
  - Age Range
  - Apple Account
  - FileVault
  - the first-boot OOBE

## Notes

- **Brave extensions:** these are force-installed by `brave.mobileconfig`, a configuration profile you approve once. Writing `/Library/Managed Preferences/com.brave.Browser.plist` with `sudo defaults write` failed on macOS 27.2.1: no error, and no file. That folder belongs to installed profiles (Screen Time puts one there too), so writing to it by hand would be a hack. Check the policy at `brave://policy` (it should say Mandatory / Platform). `cleanup.sh` removes the profile.
- **Brave settings:** the same profile turns off Rewards, Wallet, VPN, News, Leo (`BraveAIChatEnabled`), local AI, the built-in AI APIs, and Chromium's generative AI features (`GenAiDefaultSettings` = 2). Tor windows stay on. Policy settings show as managed and can't be changed in Brave until the profile is removed.
- **Cookie AutoDelete V3** (`jofioghmpdcgiiobkhmdojhjbjiejfbd`, [source](https://github.com/VasilisPlavos/Cookie-AutoDeleteV3), MIT) replaces the original, which left the Chrome Web Store with Manifest V2. It is the original's code ported to Manifest V3. Cookie Guardian had more users (7K vs 6K), but its source isn't published.
- **Location Services:** turned off with the method from the macOS 26 STIG (sudo, then restart locationd). Cleanup deletes the key like every other setting. It may stay off after that, which is fine.
- **Cleanup does not remove:**
  - Homebrew
  - copied dotfiles
  - `~/.claude` and `~/.config/ponytail`, which hold your Claude history, so they are kept on purpose
  - a hand-installed Claude Code's `~/.local/share/claude`
- **Testing in a VM:** use Tart with a vanilla image (`brew install openai/tools/tart`). There is no prebuilt macOS 27 image, so build one with `tart create --from-ipsw=latest`. You create the user yourself in Setup Assistant (admin/admin is only for the prebuilt cirruslabs images).

## Status

- **2026-12-05:** scripts written from the research in `reports/`. `test.sh` passes. Nothing has run on a real Mac yet.
- **2026-12-05:** review fixes. ponytail now installs from the dotfile instead of the `claude plugin` CLI, the cleanup prompt warns about app data, and the duplicate Homebrew install is gone.
- **2026-12-05:** first run on a real Mac (27.2.1). `sudo defaults write` into `/Library/Managed Preferences` wrote nothing, so the Brave extensions moved to `brave.mobileconfig`. Cleanup removes the profile only when it is installed, so a failed removal shows as an error.
- **2026-12-05:** second real-Mac run. `brew uninstall --zap brave-browser` failed with `Operation not permitted` on Brave's profile while Brave was still running, and left the cask half removed. Cleanup now checks for Full Disk Access first, kills the listed apps, and zaps with `--force` so a re-run finishes a half-done uninstall. Added `CLAUDE.md` with the repo's working rules.
- **2026-12-05:** third real-Mac run. The Full Disk Access check failed even with access granted: it looked for `~/Library/Application Support/com.apple.TCC` (Homebrew's path), which macOS 27 doesn't have. It now reads the system `/Library/Application Support/com.apple.TCC`, which has the same protection.
- **2026-12-05:** fourth real-Mac run finished cleanly. The Brave profile still needs its Install click. The Dock now goes on the left instead of the right.
- **2026-12-06:** dropped the DuckDuckGo extension. Brave 1.100 blocks policy installs that change the search engine on a Mac without MDM (`extensions.blocked_low_trust_policy_installs`), and DDG does. Added Cookie AutoDelete V3 to the forcelist, Brave policies that turn off Rewards, Wallet, VPN, News and AI, and Discord to the casks. Tested on the Mac: the policies are live in Managed Preferences and Cookie AutoDelete V3 installed. Discord's install and cleanup were not tested.
- **Next:** test in a Tart VM against "Done when" in `PROMPT.md`. Check these first:
  - the Brave profile installs, shows in `brave://policy`, and `cleanup.sh` removes it
  - Location Services is off (`sudo defaults read /var/db/locationd/Library/Preferences/ByHost/com.apple.locationd LocationServicesEnabled` prints 0). The write prints `sandbox_extension_issue_file failed` but exits 0
  - ponytail installs on the first `claude` launch
  - the Homebrew install works under `curl | bash`
  - the `defaultbrowser` output check
