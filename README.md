# mac-setup

Sets up a fresh Mac on macOS 27 (Apple Silicon): apps, privacy settings, Brave with its extensions and vertical tabs, and dotfiles. `setup.sh` does everything and is safe to re-run. The rest of this README is the log: clicks, limits, notes and status.

## Use

1. `curl -fsSL https://raw.githubusercontent.com/jmatura02/mac-setup-scripts/main/bootstrap.sh | bash` and enter `https://github.com/jmatura02/mac-setup-scripts.git`. It clones to `~/mac-setup`.
2. Give Terminal Full Disk Access (System Settings > Privacy & Security), then reopen it. Once is enough.
3. `~/mac-setup/setup.sh`, then make the clicks below.

Later, `~/mac-setup/refresh.sh` pulls and re-applies settings and dotfiles without installing anything.

## Clicks you still make

- Give your terminal Full Disk Access (System Settings > Privacy & Security) once, then reopen it. macOS 27 protects app data (`com.apple.macl`), so without it `brew --zap` can't remove Brave's profile even with sudo, and `refresh.sh` can't copy Brave's initial preferences. Cleanup checks for this before it asks y/N, and keeps it when it resets app permissions.
- Install the profile: `refresh.sh` opens it (named "<your username> mac-setup") when it isn't installed. Click Install in System Settings > General > Device Management. After `mac-setup.mobileconfig` changes, run `sudo profiles remove -identifier local.mac-setup` and then `refresh.sh`.
- Turn off Local Network access per app in System Settings > Privacy & Security > Local Network. No profile key or tool covers it.
- Turn off the Apple Intelligence switch itself, if it is on. There is no key for it; the profile only turns off its features.
- Confirm Brave as the default browser. macOS 27 shows the dialog twice (defaultbrowser issue #36).
- Close Brave's "Set up Brave" tab (`brave://welcome`) on first launch, and pick Dark there or in Settings > Appearance. Brave opens the tab on every first run ([source](https://github.com/brave/brave-core/blob/master/browser/ui/startup/brave_startup_tab_provider_impl.cc)); the only ways to stop it (`--no-first-run`, or a `First Run` file) also skip the initial preferences, so vertical tabs would be lost. The theme is `brave.dark_mode` in Brave's `Local State`, which no policy or initial preference sets. The tab's data-sharing questions are gone: the profile answers them.
- Log out and back in so the mouse acceleration change takes effect.
- Open `claude` once. It installs ponytail from `~/.claude/settings.json`, with auto-update on. First-run setup still shows the theme step (the dotfile already sets Dark colorblind-friendly; keep it selected) and asks "Use Claude Code's terminal setup?": pick "Yes, use recommended settings". On macOS 27 Terminal.app that only turns off the audible bell; Claude asks every first run and writes Terminal's own preferences, so the script doesn't preset it.
- Enter your sudo password.

## Skipped (needs MDM, or is not scriptable on macOS 27)

- **Notifications for apps not in the profile:** `com.apple.notificationsettings` has no wildcard, so the profile lists apps by bundle ID. A new app needs adding there, or turning off by hand. Security alerts (new login items, permission prompts, Software Update, Lockdown Mode) are left on.
- **Denying app permissions ahead of time:** only a PPPC profile can, and that payload needs MDM. `cleanup.sh` resets app permissions instead (all but Full Disk Access), so every app asks again.
- **iCloud services restrictions** (`allowCloud*`): skipped. You aren't signed in to iCloud, so they would do nothing and can't be tested.
- **XProtect malware upload off:** skipped. Nothing on the system shows whether it took effect.
- **Messages, FaceTime, App Store, Music, Game Center and Find My sign-in nags:** only MDM restrictions control these.
- **Apple Account sign-in banner and badge:** only MDM can prevent them. `refresh.sh` clears the System Settings badge (`AttentionPrefBundleIDs`), but macOS can bring it back. Disabling `followupd` would be a hack and breaks iCloud and AirDrop.
- **Setup Assistant screens:** the profile sets `SkipSetupItems`, and `refresh.sh` still writes the `DidSee*` and `LastSeen*` keys until the profile is proven on a macOS update. Neither covers the first-boot OOBE, which runs before any profile.

## Notes

- **Scripts:** `setup.sh` runs `cleanup.sh` (removes listed apps after a y/N, resets the settings list and app permissions), installs apps, then runs `refresh.sh`. `./test.sh` self-checks the settings list and `./verify.sh` asks the system whether settings took effect; neither changes anything, and `refresh.sh` runs `verify.sh` at the end. Apps, casks and the settings list are in `lib.sh`. Everything in `dotfiles/` is copied into `~`, replacing files of the same name (`~/.claude/settings.json`, `~/.zprofile`, `~/.config/nvim`, Brave's initial preferences). Bootstrap also takes a local path, for testing; switch repos with `git -C ~/mac-setup remote set-url origin <url>`.
- **The profile (`mac-setup.mobileconfig`):** installed by hand, no MDM. Apple's schema ([apple/device-management](https://github.com/apple/device-management/tree/release/mdm/profiles), `allowmanualinstall: true`) allows every payload in it on macOS: Brave policy, restrictions, notification settings, Setup Assistant skip items, firewall and screen saver. It holds:
  - restrictions: diagnostics, personalised ads, Spotlight web results, Siri, Apple Intelligence features (Writing Tools, Genmoji, Image Playground, Mail and Safari summaries, Notes transcription, ChatGPT), Handoff, Universal Control, iPhone Mirroring, AirDrop and AirPlay receiver all off. The Siri and Apple Intelligence keys are deprecated since macOS 26.4; their replacement (`intelligence.settings`, `siri.settings`) needs MDM, so these may stop working in a later macOS.
  - notifications off for the listed apps, firewall and stealth mode on, password required right after sleep
- **How `verify.sh` tests:** it asks the system for what it actually does: the firewall's own report, `sysadminctl` for the screen lock, AirDrop's live state, and whether ChatGPT shows as unavailable. For restrictions, macOS writes a derived setting into the domain each feature reads (Spotlight's `parsecEnabled`, Siri's `Assistant Allowed`, Handoff's `ActivityAdvertisingAllowed` and so on). `verify.sh` reads those the way the app does (`NSUserDefaults`, because `defaults read` skips managed values) and requires them to be forced. These checks were found by diffing the system before and after installing the profile on 27.2.1, and they fail when the profile is missing.
- **Checked by eye, because the system shows no signal:**
  - Notifications: System Settings > Notifications > any listed app shows notifications off. The notification store records the profile (each listed app's preview setting changes) but not the on/off state.
  - iPhone Mirroring, Writing Tools, Genmoji, Mail and Safari summaries and Notes transcription: macOS sets `_isAppleIntelligenceRestricted`, but these features don't write a setting of their own. With Apple Intelligence off they can't be seen either way.
  - Setup Assistant skip items: only visible at the next macOS update or with a new user.
- **Brave extensions:** these are force-installed by the profile. Writing `/Library/Managed Preferences/com.brave.Browser.plist` with `sudo defaults write` failed on macOS 27.2.1: no error, and no file. That folder belongs to installed profiles (Screen Time puts one there too), so writing to it by hand would be a hack. Check the policy at `brave://policy` (it should say Mandatory / Platform). `cleanup.sh` removes the profile.
- **Brave settings:** the same profile turns off Rewards, Wallet, VPN, News, Leo (`BraveAIChatEnabled`), local AI, the built-in AI APIs, and Chromium's generative AI features (`GenAiDefaultSettings` = 2). It also turns off sending data to Brave: usage insights (`BraveP3AEnabled`), crash reports (`MetricsReportingEnabled`), the daily usage ping (`BraveStatsPingEnabled`) and Web Discovery (`BraveWebDiscoveryEnabled`). The welcome tab hides each question whose policy is set; the crash report checkbox may still show ([brave-browser#49357](https://github.com/brave/brave-browser/issues/49357)) but stays off. `verify.sh` checks the four. Tor windows stay on. Policy settings show as managed and can't be changed in Brave until the profile is removed.
- **Brave vertical tabs:** no policy exists, only the profile pref `brave.tabs.vertical_tabs_enabled`. Brave still reads Chromium's initial preferences file (`~/Library/Application Support/BraveSoftware/Brave-Browser/Chromium Initial Preferences`, from `dotfiles/`) and copies it into a new profile. That only happens when the profile is created, so it works after `cleanup.sh` + `setup.sh`, but `refresh.sh` can't turn vertical tabs back on in an existing profile. `verify.sh` reads the pref from the profile's `Preferences`.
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
- **2026-12-06:** `brave.mobileconfig` became `mac-setup.mobileconfig`, which adds privacy restrictions, notification settings, Setup Assistant skip items, firewall and screen lock. `cleanup.sh` resets app permissions. New `verify.sh` asks the system whether each setting took effect, and `refresh.sh` runs it at the end. Installed on the Mac (27.2.1): all 21 checks pass. The profile shows as "<username> mac-setup". Not yet run through `cleanup.sh` and `setup.sh`.
- **2026-12-06:** Brave vertical tabs on through Chromium's initial preferences file, copied as a dotfile. Tested by hand on the Mac in a throwaway Brave profile: tabs came up vertical. `verify.sh` checks the pref. Not yet run through `cleanup.sh` and `setup.sh`, so the check fails on the existing profile until then.
- **2026-12-06:** reverted that, because `refresh.sh` failed copying into Brave's folder: Full Disk Access was gone. The cause was `cleanup.sh`'s `tccutil reset All`. Even without sudo it resets the system database too, and the log showed it deleting Terminal's `kTCCServiceSystemPolicyAllFiles`. Cleanup now resets a list of services that leaves out Full Disk Access, and vertical tabs are back. Shortened the top of this README to what it does and how to use it. Not yet run on the Mac.
- **2026-12-06:** Brave's welcome tab: the profile now turns off P3A, crash reports, the usage ping and Web Discovery, so the tab stops asking about them. `verify.sh` checks the four. Closing the tab and picking Dark stay clicks (no supported way, see above). Not yet installed on the Mac; reinstall the profile to get them.
- **2026-12-06:** Claude Code theme is Dark colorblind-friendly (`"theme": "dark-daltonized"` in the settings dotfile). Not yet checked on a first run.
- **2026-12-07:** Dock back on the right (`orientation` in `lib.sh`). `test.sh` passes. Not yet run on the Mac; `refresh.sh` applies it.
- **Next:** test in a Tart VM against "Done when" in `PROMPT.md`. Check these first:
  - the Brave profile installs, shows in `brave://policy`, and `cleanup.sh` removes it
  - Location Services is off (`sudo defaults read /var/db/locationd/Library/Preferences/ByHost/com.apple.locationd LocationServicesEnabled` prints 0). The write prints `sandbox_extension_issue_file failed` but exits 0
  - ponytail installs on the first `claude` launch
  - the Homebrew install works under `curl | bash`
  - the `defaultbrowser` output check
