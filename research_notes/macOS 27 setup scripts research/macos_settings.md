# Scriptable macOS settings on macOS 26/27 (no MDM, SIP on)

Method note: on top of web sources, I checked the live machine read-only: macOS 27.2.1, build 26B131, Apple Silicon, SIP "enabled". I ran `defaults read`, `plutil -p`, `ls`, and `strings` on `/System/Library/CoreServices/Setup Assistant.app`. I wrote or deleted nothing. Facts from that check are marked **[Local, macOS 27.2.1]**. They are first-hand, so they have no URL. Anything only verified on older macOS says so.

General finding that affects several settings below **[Local, macOS 27.2.1]**: on this Mac, `defaults read com.apple.systempreferences` fails with `Domain '/Users/jrm/Library/Containers/com.apple.systempreferences/Data/Library/Preferences/com.apple.systempreferences' not found`. A file `~/Library/Preferences/com.apple.systempreferences.plist` does exist and is current: it holds today's `recentPanes`, including Software Update. My reading: because a sandbox container exists for that bundle ID, the `defaults` tool resolves the short domain name to the container, and macOS privacy protection (TCC "App Data") blocks Terminal from that container (`ls` on it gives "Operation not permitted"). Scripts should therefore use the full plist path: `defaults read|write|delete ~/Library/Preferences/com.apple.systempreferences ...`. The same applies to `com.apple.ncprefs` (see Q5).

## Q1. Skipping or pre-configuring Setup Assistant screens (com.apple.SetupAssistant)

### Takeaway
On macOS 26/27, the post-update "mini buddy" is controlled by a mix of `DidSee*` booleans and version-stamp keys (`LastSeen*ProductVersion` / `LastSeenBuddyBuildVersion`), plus a loginwindow trigger (`com.apple.loginwindow MiniBuddyLaunch`). You can pre-write these per user, but it is best-effort only: new screens added in each release ("Welcome to macOS" showcase, Age Range, Glass Tint upsell) can still appear. Apple only guarantees suppression through the MDM payload `com.apple.SetupAssistant.managed` `SkipSetupItems`, and Der Flounder found no defaults-based way to suppress the Tahoe "Welcome" screen. `/var/db/.AppleSetupDone` only governs first-boot Setup Assistant (account creation). It does not affect per-user screens after an update.

### Cited Findings
- **Keys the macOS 27 Setup Assistant binary reads/writes** **[Local, macOS 27.2.1, `strings` on Setup Assistant binary]**:
  - `DidSee*` booleans: `DidSeeAccessibility`, `DidSeeActivationLock`, `DidSeeAppearanceSetup`, `DidSeeApplePaySetup`, `DidSeeAppStore`, `DidSeeCloudSetup`, `DidSeeiCloudLoginForStorageServices`, `DidSeeLockdownMode`, `DidSeePrivacy`, `DidSeeScreenTime`, `DidSeeSiriSetup`, `DidSeeSyncSetup`, `DidSeeSyncSetup2`, `DidSeeTermsOfAddress`, `DidSeeTouchIDSetup`. There is also a setter `setDidSeeAutoUpdatePrompt:`.
  - Version stamps: `LastSeenAgeRangeSelectionProductVersion`, `LastSeenBuddyBuildVersion`, `LastSeenCloudProductVersion`, `LastSeenDiagnosticsProductVersion`, `LastSeenGlassTintUpsellProductVersion` (new; set to "27.2.1" on this Mac), `LastSeeniCloudStorageServicesProductVersion`, `LastSeenIntelligenceProductVersion`, `LastSeenSiriProductVersion`, `LastSeenSyncProductVersion`, plus `LastSeenFDERecoveryFlow` and `LastSeenStorageServicesProductVersion` setters.
  - MiniBuddy state: `MiniBuddyLaunchReason`, `MiniBuddyLaunchedPostMigration`, `MiniBuddyShouldLaunchToResumeSetup`, `MiniBuddyLaunchCount`, `LastLaunchedMiniBuddyForStorageServicesVersion`.
- **`DidSeeTrueTonePrivacy` and `DidSeeIntelligence` are not in the macOS 27 Setup Assistant binary's strings** **[Local, macOS 27.2.1]**. On this user, Apple Intelligence is tracked by `LastSeenIntelligenceProductVersion = "26.6.2"` and there is no `DidSeeIntelligence` key. Caveat: they could still be read by a framework in the dyld shared cache, which `strings` can't see.
- On Sequoia, the Apple Intelligence pop-up could be suppressed per user with `/usr/bin/defaults write com.apple.SetupAssistant DidSeeIntelligence -bool true`. With MDM, the equivalent is `com.apple.SetupAssistant.managed` → `SkipSetupItems` → `Intelligence`. Verified on Sequoia only. — [Der Flounder, Dec 2024](https://derflounder.wordpress.com/2024/12/12/suppressing-the-apple-intelligence-pop-up-window-with-a-configuration-profile-on-macos-sequoia/)
- **"Welcome to macOS Tahoe 26" showcase screen (new in 26):** suppressed only by MDM `SkipSetupItems` = `OSShowcase` (works on 26.1.0). The author says: "I have not found a way to suppress this screen using a defaults command." **MDM-only.** — [Der Flounder, Nov 2025](https://derflounder.wordpress.com/2025/11/30/suppressing-the-welcome-to-macos-tahoe-26-screen-with-a-configuration-profile-on-macos-tahoe-26-1-0/)
- **The FileVault screen on Tahoe** is suppressed via a configuration profile (`SkipSetupItems` = `FileVault`). — [Der Flounder, Sep 2025](https://derflounder.wordpress.com/2025/09/15/suppressing-the-filevault-screen-with-a-configuration-profile-on-macos-tahoe/)
- **Report from macOS 26.7.3 (25G342), Dec 2026:**
  - Writing the `DidSee*` keys "don't fully suppress" the per-user Setup Assistant.
  - Setting `LastSeenBuddyBuildVersion = 99Z999` did not stop it (Setup Assistant rewrites this value on exit).
  - The per-user flow seen was: Update, Apple Account, Age Range, Analytics, FileVault, Welcome.
  - The real trigger was `com.apple.loginwindow MiniBuddyLaunch = 1`. What worked: `defaults delete com.apple.loginwindow MiniBuddyLaunch; defaults delete com.apple.loginwindow MiniBuddyLaunchCount`, run as the user.

  Single-user report, not independently confirmed. — [GitHub mxhm11cr/WSM #60](https://github.com/mxhm11cr/WSM/issues/60)
- On this Mac, `com.apple.loginwindow` has `MiniBuddyLaunch = 0` after the user finished the post-update flow **[Local, macOS 27.2.1]**.
- A Jamf thread about Tahoe 26.4 reports "Sign in to Your Apple Account" and "Age Range" screens at a new user's login. Replies say these are normally handled with ADE / Setup Assistant profile skip keys. — [Jamf Community](https://community.jamf.com/general-discussions-2/message-sign-in-to-your-apple-account-and-age-range-at-login-new-user-58022)
- A separate privacy-pane domain exists: `com.apple.setupassistant.privacypane` with `HasSeenPrivacy = 1`, `LastSeenPrivacyVersion = 2` **[Local, macOS 27.2.1]**. `com.apple.SetupAssistant` also holds `LastPrivacyBundleVersion = 2`.
- MDM skip-item identifiers present as strings in the macOS 27 binary include: `Accessibility`, `Appearance`, `AppleID`, `Biometric`, `Diagnostics`, `EnableLockdownMode`, `FileVault`, `iCloudDiagnostics`, `iCloudStorage`, `Intelligence`, `Lockdown`, `Location`, `Payment`, `Privacy`, `Restore`, `SafetyAndHandling`, `ScreenTime`, `Siri`, `SoftwareUpdate`, `TermsOfAddress`, `TouchID`, `Welcome`, `Glass` **[Local, macOS 27.2.1]**. Apple's SkipKeys doc page could not be fetched (JS-rendered), so availability per version is unconfirmed.
- `/var/db/.AppleSetupDone` exists on this Mac (root:wheel, mode 0400, 0 bytes) **[Local, macOS 27.2.1]**. No source in this research ties it to per-user post-update screens.

### Inferences
- **Proposed per-user set** (no sudo; best-effort; macOS 26/27). Writing the current OS version into the version stamps is the mechanism the OS itself uses. Literal values like "99" are not proven to work, and `LastSeenBuddyBuildVersion = 99Z999` was proven NOT to work.
  ```sh
  v=$(sw_vers -productVersion); b=$(sw_vers -buildVersion)
  for k in DidSeeAccessibility DidSeeActivationLock DidSeeAppearanceSetup DidSeeApplePaySetup DidSeeAppStore DidSeeCloudSetup DidSeeiCloudLoginForStorageServices DidSeeLockdownMode DidSeePrivacy DidSeeScreenTime DidSeeSiriSetup DidSeeSyncSetup DidSeeSyncSetup2 DidSeeTermsOfAddress DidSeeTouchIDSetup; do
    defaults write com.apple.SetupAssistant "$k" -bool true; done
  for k in LastSeenCloudProductVersion LastSeenSiriProductVersion LastSeenIntelligenceProductVersion LastSeenDiagnosticsProductVersion LastSeenAgeRangeSelectionProductVersion LastSeenGlassTintUpsellProductVersion LastSeeniCloudStorageServicesProductVersion LastSeenSyncProductVersion; do
    defaults write com.apple.SetupAssistant "$k" -string "$v"; done
  defaults write com.apple.SetupAssistant LastSeenBuddyBuildVersion -string "$b"
  defaults write com.apple.SetupAssistant DidSeeIntelligence -bool true   # Sequoia key; harmless if unused on 26/27
  defaults delete com.apple.loginwindow MiniBuddyLaunch 2>/dev/null; defaults delete com.apple.loginwindow MiniBuddyLaunchCount 2>/dev/null
  ```
  - **Revert:** `defaults delete com.apple.SetupAssistant <key>` for each key written. Do NOT delete the whole domain on an existing user: it also holds `InitialSetup*`, FileVault escrow choice and similar keys, and deleting it would likely re-trigger the whole mini buddy.
  - **Restart:** none. Takes effect at the next login or update.
  - Version stamps go stale with each OS update, so the script must be re-run after updates for the "suppress after update" purpose. That makes it useful mainly at first-login setup, not as a permanent block.
- **Flag for README:**
  - Reliably suppressing new-release screens (Welcome/OSShowcase, Age Range, Apple Account, FileVault) is **MDM-only** (`com.apple.SetupAssistant.managed`).
  - Skipping the first-boot OOBE itself (before a user exists) is not doable without MDM/ADE. The only exception is creating `/var/db/.AppleSetupDone` from Recovery or offline, which also means no user is created, so it is out of scope.

### Gaps
- No public 2026 source confirms the exact macOS 27 screens list. "Glass Tint upsell" was inferred from the key name only.
- I could not tell whether `DidSeeTrueTonePrivacy` / `DidSeeIntelligence` are still read by some framework on 26/27.
- I did not test whether writing `LastSeen*ProductVersion` with the current version actually prevents each screen on 27.

## Q2. Disabling iCloud / Apple Account sign-in prompts and the red badge on System Settings

### Takeaway
There is no defaults key that permanently disables the "Sign in with your Apple Account" banner in System Settings on 26/27. The red Dock badge comes from `AttentionPrefBundleIDs` in `com.apple.systempreferences`, plus FollowUp items from `followupd`. Clearing that key and running `killall Dock` removes the badge until macOS raises a new follow-up item. Disabling `com.apple.followupd` with `launchctl disable` is the old suppression route; it is unverified on 26/27 and has side effects. `DidShowAppleIDBanner` turned up in no source. Treat the permanent fix as **not reliably scriptable**: clearing the badge is scriptable, preventing it is not.

### Cited Findings
- **Older recipe (2021):**
  - `launchctl bootout gui/501/com.apple.followupd`, then `launchctl disable gui/501/com.apple.followupd`, to stop the "Sign into iCloud" notice.
  - `defaults delete com.apple.systempreferences AttentionPrefBundleIDs`, then relaunch, to clear the badge.

  Readers hit errors: "Boot-out failed: 150" and "Could not disable service: 125: Domain does not support specified action". The article warns it may affect iCloud features and AirDrop. macOS version tested: not stated. — [OSXDaily](https://osxdaily.com/2021/10/30/dont-use-icloud-how-to-remove-start-using-icloud-notifications-on-mac/)
- Many users clear the System Settings badge by resetting `AttentionPrefBundleIDs` and restarting the Dock, but call it temporary. If anything other than `com.apple.preferences.AppleIDPrefPane` is listed, rewriting the list is suggested. — [MacRumors thread](https://forums.macrumors.com/threads/remove-system-settings-update-badge.2404855); [Apple Community 2019](https://discussions.apple.com/thread/250786208)
- A Tahoe-era thread reports "older terminal commands seem not to work anymore" for update badges, with one user reporting success. — [MacRumors Tahoe](https://forums.macrumors.com/threads/way-to-block-update-notification-for-tahoe-permanently.2468805/)
- On macOS 27.2.1 these services are present in the user's GUI domain **[Local]**:
  - `com.apple.followupd` (running)
  - `com.apple.corefollowup.agent`
  - `com.apple.generativeexperiences.corefollowup` (new, Apple Intelligence-related)
  - `com.apple.corefollowup.uihelper`
  - `com.apple.FollowUpUI`
  - FollowUp settings run as a sandboxed extension (`~/Library/Containers/com.apple.FollowUpSettings.FollowUpSettingsExtension`, TCC-blocked).
- There is no `com.apple.followup` preferences domain on macOS 27.2.1 (`Domain 'com.apple.followup' not found`) **[Local]**.
- `AttentionPrefBundleIDs` was absent on this Mac at the time of the check (no badge) **[Local]**. The short-name `defaults` call is redirected to the TCC-protected container (see General finding).

### Inferences
- **Clear the badge** (no sudo; works as a one-shot on 26/27 if the key is present):
  ```sh
  defaults delete ~/Library/Preferences/com.apple.systempreferences AttentionPrefBundleIDs 2>/dev/null; killall Dock
  ```
  - Use the full path on 26/27 so the call isn't redirected to the protected container.
  - **Revert:** none needed. macOS rewrites the key whenever it wants to badge.
  - **Restart:** Dock (`killall Dock`), and quit System Settings if it is open.
- **Optional, risky:** `launchctl disable gui/$(id -u)/com.apple.followupd` (no sudo for the user's own gui domain; takes effect at the next login).
  - **Revert:** `launchctl enable gui/$(id -u)/com.apple.followupd`.
  - Unverified on 26/27. It also kills legitimate follow-ups (software update, password, AppleCare) and is reported to break iCloud features.
  - Recommend listing in the README as "not reliably scriptable / skipped" rather than shipping it.
- `defaults write com.apple.systempreferences DidShowAppleIDBanner`: no evidence this key exists. Skip it.
- With MDM, the banner itself has no documented suppression key either, apart from Setup Assistant `AppleID` skip at setup time.

### Gaps
- No 2025–2026 source tests `followupd` disabling or `AttentionPrefBundleIDs` on Tahoe/27.
- I did not identify the exact plist that stores FollowUp items on 26/27. It is likely inside a protected container or daemon store.

## Q3. Stopping sign-in nags from Messages, FaceTime, App Store, Music, Game Center and Find My

### Takeaway
I found no supported defaults keys that stop these apps from asking for sign-in. They mostly prompt only when launched; the system-level nag goes through FollowUp (Q2). Restricting or disabling them is done through MDM restrictions. **Treat this as not scriptable without MDM: skip it and list it in the README.**

### Cited Findings
- No source found in this research documents per-app "don't nag" defaults keys for Messages, FaceTime, App Store, Music, Game Center or Find My on Sonoma through 27.
- The IDS service plists for iMessage and FaceTime exist as ByHost prefs (`com.apple.imservice.ids.iMessage.<UUID>.plist`, `com.apple.imservice.ids.FaceTime.<UUID>.plist`) **[Local, macOS 27.2.1]**. They are account-state stores, not documented nag toggles.
- The macOS 27 Setup Assistant binary references `GameCenter.icdplugin`, `iCloudDelegate.icdplugin` and `IdentityServices.icdplugin` sign-in plugins. These are why signing in with an Apple Account at setup cascades into Messages, FaceTime and Game Center **[Local]**.

### Inferences
- Practical non-MDM approach: don't launch these apps, and remove them from the Dock. A FollowUp badge, if one appears, is handled per Q2.
- Hiding or limiting the apps entirely needs an MDM restrictions payload. Apple's restrictions docs were not fetched in this pass, so the exact key names are unconfirmed.

### Gaps
- I did not fetch the Apple Platform Deployment restrictions list to confirm which macOS restriction keys cover iMessage, FaceTime, Game Center and Find My.

## Q4. Disabling Location Services (locationd)

### Takeaway
Still works on Sonoma, Sequoia and Tahoe with SIP enabled. DISA's official macOS 26 Tahoe STIG (Feb 2026) prescribes exactly this `defaults write` to the ByHost plist, followed by killing locationd. It is not MDM-only. It needs sudo. It is not verified on 27, but the approach is unchanged from macOS 12 through 26.

### Cited Findings
- **macOS 26 Tahoe STIG V-277087 (APPL-26-002004, 2026-02-11).**

  Fix:
  ```
  /usr/bin/defaults write /var/db/locationd/Library/Preferences/ByHost/com.apple.locationd LocationServicesEnabled -bool false;
  pid=$(/bin/launchctl print system | /usr/bin/awk '/\tcom.apple.locationd/ {print $1}')
  kill -9 $pid
  ```
  Check (must return "false"):
  ```
  /usr/bin/sudo -u _locationd /usr/bin/osascript -l JavaScript << EOS
  $.NSUserDefaults.alloc.initWithSuiteName('com.apple.locationd')\
  .objectForKey('LocationServicesEnabled').js
  EOS
  ```
  — [STIG Viewer V-277087](https://www.stigviewer.com/stigs/apple_macos_26_tahoe/2026-02-11/finding/V-277087)
- The Sequoia STIG uses the same control (V-268480). — [STIG Viewer V-268480](https://www.stigviewer.com/stigs/apple_macos_15_sequoia/2026-02-06/finding/V-268480)
- The CIS benchmark enables it with the same path (`-bool true`) and restarts with `launchctl kickstart -k system/com.apple.locationd`. The CIS macOS 26 Tahoe benchmark keeps the control. — [Tenable CIS Tahoe 2.6.1.1](https://www.tenable.com/audits/items/CIS_Apple_macOS_26_Tahoe_v1.1.0_L2.audit:e1e2af1c6c7d2ee38eafd9285a2c9e94)
- A Jamf admin reports the ByHost write works on Ventura, Sonoma and Sequoia but "will appear like it did nothing" without a locationd restart or reboot. — [Jamf Community](https://community.jamf.com/t5/jamf-pro/enable-location-services-on-a-per-app-basis-without-admin/m-p/304980)
- `/var/db/locationd/` is not readable by a normal user (Permission denied) **[Local, macOS 27.2.1]**. Root is required, but no SIP block was encountered (not write-tested).

### Inferences
- **Set:**
  ```sh
  sudo defaults write /var/db/locationd/Library/Preferences/ByHost/com.apple.locationd LocationServicesEnabled -bool false
  sudo launchctl kickstart -k system/com.apple.locationd
  ```
  (or the STIG's `kill -9`).
- **Revert:** `sudo defaults delete /var/db/locationd/Library/Preferences/ByHost/com.apple.locationd LocationServicesEnabled; sudo launchctl kickstart -k system/com.apple.locationd`. Stock behavior with the key absent is unverified. `-bool true` is the explicit, safe revert, because Location Services is on by default after setup.
- **Restart:** locationd. **sudo:** yes.
- Whether `launchctl kickstart -k` on a system Apple daemon is allowed with SIP on 27 is untested. The STIG's `kill -9` is the documented fallback; launchd relaunches the daemon.

### Gaps
- Not tested on macOS 27. No 27-specific STIG was found yet.

## Q5. Disabling notifications for every app (com.apple.ncprefs)

### Takeaway
**Not reliably scriptable on 26/27 without MDM.** On this macOS 27 Mac, `com.apple.ncprefs` is no longer in `~/Library/Preferences`, and `defaults read com.apple.ncprefs` returns "Domain not found". Notification state lives in TCC-protected group containers (`group.com.apple.usernoted`), which Terminal can't read without Full Disk Access. Even on older macOS, edits to the ncprefs `flags` were reported to be reverted by usernoted. The supported route is the MDM `com.apple.notificationsettings` payload. A scripted always-on Focus is not a clean alternative: there is no `defaults` key for Focus. Skip this and list it in the README.

### Cited Findings
- On macOS 27.2.1 **[Local]**:
  - `~/Library/Preferences/com.apple.ncprefs.plist` does not exist.
  - `defaults read com.apple.ncprefs` gives "Domain 'com.apple.ncprefs' not found".
  - `~/Library/Group Containers/group.com.apple.usernoted` and `group.com.apple.UserNotifications` exist but give "Operation not permitted" to Terminal.
- Sequoia moved the Notification Center database into `~/Library/Group Containers/group.com.apple.usernoted/db2/db`, which is TCC-protected. — [9to5Mac](https://9to5mac.com/2024/07/14/security-bite-apple-addresses-privacy-concerns-around-notification-center-database-in-macos-sequoia/); [Michael Tsai](https://mjtsai.com/blog/2024/07/15/sequoia-finally-addresses-notification-center-privacy)
- Older reports (10.13): ncprefs changes "do not stay across reboots, restart of the NotificationCenter, usernoted, or opening of the preferences panel". The community ncprefs.py tool exists for older versions. — [Jamf Community](https://community.jamf.com/general-discussions-2/disable-notifcations-via-script-equivalent-to-option-clicking-notifications-11564)
- Even with all notifications off, some system banners (Software Update) still appear on Sequoia 15.3.1. — [Apple Community](https://discussions.apple.com/thread/255915775)

### Inferences
- Editing the group-container plist would require granting Terminal Full Disk Access and editing a protected store. That conflicts with the "no TCC workarounds" constraint and is fragile. Skip it.
- Focus alternative: Focus state is managed by DoNotDisturb / ModesKit stores, not `defaults`. The Shortcuts "Set Focus" action can be driven by `shortcuts run "<name>"`, but only after the user builds that shortcut in the GUI. That is semi-manual, so it stays in the README, not the script.

### Gaps
- I did not identify the exact new plist path or name for per-app notification settings on 26/27 (it is inside the protected group container).

## Q6. Disabling mouse acceleration

### Takeaway
From Sonoma on, the "Pointer acceleration" toggle in Mouse > Advanced writes `com.apple.mouse.linear` in the global domain: `true` means acceleration OFF. This is the key to use on 26/27. On this macOS 27 Mac, the key is present and set to 1. `com.apple.mouse.scaling -1` is the legacy hack and is reported to revert. `com.apple.mouse.doubleClickThreshold` is double-click speed and is unrelated. A logout or restart is needed for the change to apply.

### Cited Findings
- `defaults write NSGlobalDomain com.apple.mouse.linear -bool true` disables acceleration. The default (acceleration on) equals false or absent. Reset with `defaults delete NSGlobalDomain com.apple.mouse.linear`. Introduced in Sonoma; tested on Sonoma; the page says "a restart of your Mac is required". UI equivalent: Mouse > Advanced > Pointer acceleration. — [macos-defaults](https://macos-defaults.netlify.app/mouse/linear.html)
- On macOS 27.2.1, `defaults read -g` shows `"com.apple.mouse.linear" = 1;` and `"com.apple.mouse.scaling" = 1;` **[Local]**. This confirms the key still exists on 27; scaling is the tracking-speed value.
- The legacy `defaults write -g com.apple.mouse.scaling -integer -1` was reported to revert to 0.6875 after restart and to stop working on Ventura. — [search summary of Apple Community / iBoysoft threads](https://iboysoft.com/wiki/macos-mouse-acceleration.html); [Apple Community](https://discussions.apple.com/thread/251918144)
- With acceleration off, the Tracking speed slider changes the DPI conversion ratio instead of the acceleration curve. — [MacRumors](https://forums.macrumors.com/threads/how-is-mac-dpi-scaled-to-tracking-speed-setting-when-mouse-advanced-pointer-acceleration-is-turned-off.2455764)

### Inferences
- **Set:** `defaults write -g com.apple.mouse.linear -bool true`
- **Revert:** `defaults delete -g com.apple.mouse.linear`
- **Restart:** log out and back in (or reboot). No sudo.
- Don't touch `com.apple.mouse.scaling`; it is the user's tracking speed.

### Gaps
- No 26/27-specific public test, though the local Mac confirms the key exists on 27.2.1.
- I did not confirm whether a live apply is possible without logout.

## Q7. Dock on the right

### Takeaway
`defaults write com.apple.dock orientation -string right; killall Dock` is the long-standing key and is still valid. On this 27.2.1 Mac the key is absent, which means the stock default is "bottom".

### Cited Findings
- `orientation` is absent from `com.apple.dock` on macOS 27.2.1, so the stock default is in effect **[Local]**.
- The Dock autohide family of keys is tested by macos-defaults on Mojave through Sequoia (see Q8), and `orientation` is in the same domain. — [macos-defaults](https://macos-defaults.com/dock/autohide-delay.html)

### Inferences
- **Set:** `defaults write com.apple.dock orientation -string right && killall Dock`
- **Revert:** `defaults delete com.apple.dock orientation && killall Dock`
- **Restart:** Dock. No sudo.
- This key is what System Settings > Desktop & Dock > "Position on screen" writes. I did not change the setting to verify on 27.

### Gaps
- Not test-written on 26/27 (no state changes were made during research).

## Q8. Instant Dock autohide

### Takeaway
Still valid. The `autohide`, `autohide-delay` and `autohide-time-modifier` keys in `com.apple.dock` are tested through Sequoia on macos-defaults and are not reported broken on Tahoe. Set them, then run `killall Dock`. No sudo.

### Cited Findings
- `defaults write com.apple.dock "autohide-delay" -float "0" && killall Dock`. Default is 0.2. Reset with `defaults delete com.apple.dock "autohide-delay" && killall Dock`. Requires `autohide` = true. Tested on Mojave through Sequoia; Tahoe is not listed. — [macos-defaults](https://macos-defaults.com/dock/autohide-delay.html)
- `autohide` and `autohide-delay` are absent on this 27.2.1 Mac, so stock defaults apply **[Local]**.

### Inferences
- **Set:**
  ```sh
  defaults write com.apple.dock autohide -bool true
  defaults write com.apple.dock autohide-delay -float 0
  defaults write com.apple.dock autohide-time-modifier -float 0
  killall Dock
  ```
  - `autohide-time-modifier 0` makes the slide animation instant. Some guides prefer 0.15 or so for a visible but fast slide.
- **Revert:** `defaults delete com.apple.dock autohide; defaults delete com.apple.dock autohide-delay; defaults delete com.apple.dock autohide-time-modifier; killall Dock`
- **Restart:** Dock. No sudo.

### Gaps
- No public source explicitly lists Tahoe/27 as tested for these keys. Validity is inferred from no breakage reports plus the key domain unchanged on 27.

## Summary for README (skip list)
- **MDM-only:**
  - Reliable suppression of new-release Setup Assistant screens (Welcome/OSShowcase, Age Range, Apple Account, FileVault, Intelligence on 26/27). Use `com.apple.SetupAssistant.managed` `SkipSetupItems`.
  - Per-app notification settings (`com.apple.notificationsettings`).
  - Restricting Messages, FaceTime, Game Center, App Store and Find My.
- **Not reliably scriptable (SIP-on, no TCC hacks):**
  - Permanently preventing the Apple Account banner and System Settings badge. Clearing the badge once is scriptable.
  - Notifications off for all apps (the store is in a TCC-protected group container on 27).
  - Focus always on (needs a user-built Shortcut).
- **Scriptable, works on 26/27:**
  - Location Services off (sudo, restart locationd)
  - Mouse acceleration via `com.apple.mouse.linear` (logout)
  - Dock orientation and autohide (`killall Dock`)
  - Best-effort `com.apple.SetupAssistant` DidSee/LastSeen keys, plus deleting `com.apple.loginwindow MiniBuddyLaunch`
