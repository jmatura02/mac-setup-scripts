# Brave browser: scripted install, default browser, and force-installed extensions on macOS 27 (Apple Silicon, Dec 2026)

## Homebrew cask name and what `--zap` removes

### Takeaway
The cask is `brave-browser` (`brew install --cask brave-browser`). It updates itself (`auto_updates: true`) and needs macOS 13 or later. `brew uninstall --zap --cask brave-browser` deletes the app plus the user's Brave profile, caches and preferences plist. It does not touch `/Library/Managed Preferences` or installed configuration profiles, so policy cleanup is a separate step.

### Cited Findings
- Cask token `brave-browser`, version `1.100.62.0,200.62`, arm64 DMG from `updates-cdn.bravesoftware.com/sparkle/Brave-Browser/stable-arm64/...`, `auto_updates: true`, `depends_on macos >= 13`, app artifact `/Applications/Brave Browser.app` — [formulae.brew.sh cask JSON](https://formulae.brew.sh/api/cask/brave-browser.json)
- Zap stanza, trash: `~/Library/Application Support/BraveSoftware/Brave-Browser`, `~/Library/Caches/BraveSoftware/Brave-Browser`, `~/Library/Caches/com.brave.Browser`, `~/Library/HTTPStorages/com.brave.Browser`, `~/Library/Preferences/com.brave.Browser.plist`, `~/Library/Saved Application State/com.brave.Browser.savedState`; rmdir: `~/Library/Application Support/BraveSoftware`, `~/Library/Caches/BraveSoftware`. No separate `uninstall` stanza beyond removing the app — [formulae.brew.sh cask JSON](https://formulae.brew.sh/api/cask/brave-browser.json)

### Inferences
- Zap deletes `~/Library/Preferences/com.brave.Browser.plist`, so it also removes any user-level `defaults write com.brave.Browser ...` keys. It does not remove `/Library/Managed Preferences/com.brave.Browser.plist` or a Brave config profile.
- Revert: `brew uninstall --zap --cask brave-browser`. Without `--zap`, the profile data stays.

### Gaps
- I did not test the cask install on a real macOS 27 machine. The cask's only OS requirement is `>= 13`.

## Setting the default browser from a script on macOS 26/27

### Takeaway
Use `brew install defaultbrowser` then `defaultbrowser browser`. Brave's bundle ID `com.brave.Browser` shows up in the tool under the short name **`browser`**, not `brave`. macOS always asks the user to confirm. On macOS 27, `defaultbrowser` 1.1 shows **two** confirmation dialogs, one for http and one for https, so the user must click "Use Brave" in both. To revert, run `defaultbrowser safari`, which also asks for confirmation. The tool still works but is barely maintained.

### Cited Findings
- `defaultbrowser` formula: version 1.1, MIT, not deprecated or disabled, bottles include `arm64_golden_gate` and `arm64_tahoe` (plus older) — [formulae.brew.sh defaultbrowser JSON](https://formulae.brew.sh/api/formula/defaultbrowser.json)
- Usage `defaultbrowser <name>`. Running it with no arguments lists HTTP handlers and stars the current one — [kerma/defaultbrowser README](https://github.com/kerma/defaultbrowser)
- The source builds the short name from the last part of the bundle ID, lowercased. It calls `LSSetDefaultHandlerForURLScheme` separately for `http` and `https` — [main.m](https://raw.githubusercontent.com/kerma/defaultbrowser/master/src/main.m)
- Brave appears as `browser` (`com.brave.Browser (browser)`). Arc (`company.thebrowser.Browser`) also maps to `browser`, so the names collide if both are installed (open PR #32, unmerged) — [issue #32](https://github.com/kerma/defaultbrowser/pull/32); [issue #25](https://github.com/kerma/defaultbrowser/issues/25)
- Last commit to master was 2024-09-04. Issue #28 "Is this project being maintained?" (2024) is still open — [GitHub API commits/issues for kerma/defaultbrowser](https://api.github.com/repos/kerma/defaultbrowser/issues?state=all)
- macOS 27.0 (build 26A428), defaultbrowser 1.1: "Two macOS confirmation dialogs appear for a single invocation… never happened on 26 or older" (issue #36, 2026-09-21, open) — [issue #36](https://github.com/kerma/defaultbrowser/issues/36)
- PR #37 (2026-11-27, open) switches to `NSWorkspace setDefaultApplicationAtURL:toOpenURLsWithScheme:` and reports "one prompt appears" on macOS 26 and 27. It is not merged or released — [PR #37](https://github.com/kerma/defaultbrowser/pull/37)
- Chromium's `--make-default-browser` switch (in `chrome_browser_main.cc`) calls `shell_integration::SetAsDefaultBrowser()` and exits. It is blocked if the `DefaultBrowserSettingEnabled` policy is false — [chrome_browser_main.cc](https://chromium.googlesource.com/chromium/src/+/main/chrome/browser/chrome_browser_main.cc)
- On Mac, `SetAsDefaultBrowser` uses `NSWorkspace setDefaultApplicationAtURL` for `http`, then `https` only if the first succeeded, to avoid a second prompt. On macOS 26.4+ it skips the HTML content-type registration because it caused a duplicate Finder prompt (crbug 496408111). Code comments say CoreServicesUIAgent shows the confirmation dialog — [shell_integration_mac.mm](https://chromium.googlesource.com/chromium/src/+/main/chrome/browser/shell_integration_mac.mm)

### Inferences
- No method sets the default browser silently on macOS 26/27. Every route goes through the CoreServicesUIAgent confirmation dialog.
- `"/Applications/Brave Browser.app/Contents/MacOS/Brave Browser" --make-default-browser` should give a single prompt on macOS 27, because upstream Chromium already has the one-prompt logic. Brave is Chromium-based and inherits the switch. Risk: the process exits right after the call, and the https step runs in an async completion handler, so https may not get set. This is unverified for Brave on macOS 27, so verify after running it.
- `open -a "Brave Browser"` only launches the app. It does not set the default. Brave then shows its own "make default" prompt in the browser.
- For a script: `defaultbrowser browser` and tell the user to accept both dialogs. Check with `defaultbrowser` (the starred entry). Revert with `defaultbrowser safari`.

### Gaps
- I found no first-hand report of Brave's `--make-default-browser` on macOS 26 or 27.
- Whether Brave's current build carries the upstream 26.4+ duplicate-prompt fix depends on its Chromium base. Not checked.

## Brave policies on macOS without MDM (ExtensionInstallForcelist)

### Takeaway
User-level `defaults write com.brave.Browser ExtensionInstallForcelist ...` does **not** work. Chromium reads non-forced CFPreferences values as *recommended*, and ExtensionInstallForcelist cannot be a recommended policy, so it is ignored. The value must be *forced* (mandatory), which in practice means it lives in `/Library/Managed Preferences`.

Two ways to get it there without MDM:
1. **Simplest supported route: a local `.mobileconfig` profile.** Its Custom Settings payload targets domain `com.brave.Browser`. The user opens it and approves it once in System Settings > General > Device Management. No MDM is needed.
2. **Script-only route:** `sudo` write `/Library/Managed Preferences/com.brave.Browser.plist`. Brave's own docs show this path with PlistBuddy, so it is a documented technique, not a hack. Apple does not document hand-placed files there, and nothing I found says whether macOS keeps them.

Verdict: MDM is not required. Fully silent, supported installation is not possible: either click once to approve a profile, or rely on an undocumented root-written file.

### Cited Findings
- Brave's Group Policy page: policies can be set with `defaults write com.brave.Browser <Policy> <value>`. Example given: `IncognitoModeAvailability` set to 1. Beta and Nightly use `com.brave.Browser.beta` and `.nightly`. "Some policies on macOS must be set in a managed environment." It gives PlistBuddy commands against `/Library/Managed Preferences/com.brave.Browser.plist` (for example, adding or deleting `BraveWalletDisabled`). It says `.mobileconfig` should work but support is limited. The page uses both `com.brave.Browser.plist` and `com.brave.browser.plist` — [Brave Help Center: Group Policy](https://support.brave.app/hc/en-us/articles/360039248271) (direct fetch returned 403; content via search-engine extract, so treat wording as paraphrase)
- Chromium macOS loader: for each policy key it reads the value with CFPreferences. `forced = AppValueIsForced(...)` gives `POLICY_LEVEL_MANDATORY`, otherwise `POLICY_LEVEL_RECOMMENDED`. All are tagged `POLICY_SOURCE_PLATFORM`. It watches `/Library/Managed Preferences/<login>/<bundle_id>.plist`. On machines it does not see as managed, it filters "sensitive policies" — [policy_loader_mac.mm](https://chromium.googlesource.com/chromium/src/+/main/components/policy/core/common/policy_loader_mac.mm)
- `AppValueIsForced` maps to `CFPreferencesAppValueIsForced`. Values from the any-user managed source count as machine scope — [preferences_mac.mm](https://chromium.googlesource.com/chromium/src/+/main/components/policy/core/common/preferences_mac.mm)
- The ExtensionInstallForcelist definition has features `dynamic_refresh: true, per_profile: true` and no `can_be_recommended`. It is tagged `full-admin-access`. The description says: "On macOS instances, apps and extensions from outside the Chrome Web Store can only be force installed if the instance is managed via MDM, joined to a domain via MCX or enrolled in Chrome Enterprise Core." Example value: `aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa;https://clients2.google.com/service/update2/crx`. Removing an ID from the list uninstalls that extension — [ExtensionInstallForcelist.yaml](https://chromium.googlesource.com/chromium/src/+/main/components/policy/resources/templates/policy_definitions/Extensions/ExtensionInstallForcelist.yaml)
- Chromium dev (Owen Min, 2017): "ExtensionInstallForcelist only works when the policy level is Mandatory. In other word, the plist file must be put into Managed Preferences. Otherwise, the policy will be ignored." (macOS 10.12 era) — [chromium-dev thread](https://groups.google.com/a/chromium.org/g/chromium-dev/c/QhkHSckZdOA)
- On macOS 27, the user installs a downloaded profile at System Settings > General > Device Management > Downloaded (double-click, review, Install). Profiles are removed from the same pane. Removing a profile deletes its settings — [Apple: Use configuration profiles (macOS 27)](https://support.apple.com/en-za/guide/mac-help/mh35561/27/mac/27)
- A third-party guide says a downloaded profile must be installed from System Settings within about 8 minutes on macOS 13+, and some privileged payloads (PPPC, kext and system-extension allow-lists) require MDM. Custom app preference payloads are not on that list — [Inventive HQ](https://inventivehq.com/knowledge-base/macos/how-to-create-macos-configuration-profile)
- Apple Developer Forums (macOS 15): writing managed settings with `dscl`/MCX on non-MDM Macs intermittently fails to create files in `/Library/Managed Preferences` — [Apple Developer Forums 767845](https://developer.apple.com/forums/thread/767845)
- Brave community bug: on macOS, `BraveAIChatEnabled` and `BraveWalletDisabled` appear on brave://policy, but the features still work. This affects Brave-specific policies; it is not evidence about ExtensionInstallForcelist — [Brave Community](https://community.brave.app/t/bug-report-brave-on-macos-ignores-braveaichatenabled-and-bravewalletdisabled-group-policy-rules/625130)
- A third-party guide uses a full policy plist at `/Library/Managed Preferences/com.brave.Browser.plist` and says managed policies override user settings — [bxtgeek: debloating Brave on macOS](https://bxtgeek.github.io/posts/debloating-brave-browser-on-macos-using-policies/)
- Once policies apply, Brave shows "Managed by your organization", and the policy source is shown as "Platform" — [Brave Community](https://community.brave.com/t/disabling-managed-by-your-organisation-macos-howto/600911)

### Inferences
- **Do not use** `defaults write com.brave.Browser ExtensionInstallForcelist` (user domain). Expect brave://policy to list it at Recommended level with an error/ignored status, and no extensions installed. Simple non-sensitive policies that can be recommended may still work that way, which is probably why Brave's page shows `defaults write` for some policies.
- **Option A, recommended, one click.** Create `brave-extensions.mobileconfig` with payload type `com.apple.ManagedClient.preferences`:
  ```xml
  <?xml version="1.0" encoding="UTF-8"?>
  <!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
  <plist version="1.0"><dict>
    <key>PayloadType</key><string>Configuration</string>
    <key>PayloadVersion</key><integer>1</integer>
    <key>PayloadIdentifier</key><string>local.brave.policy</string>
    <key>PayloadUUID</key><string>REPLACE-WITH-uuidgen-1</string>
    <key>PayloadDisplayName</key><string>Brave extensions</string>
    <key>PayloadScope</key><string>System</string>
    <key>PayloadContent</key><array><dict>
      <key>PayloadType</key><string>com.apple.ManagedClient.preferences</string>
      <key>PayloadVersion</key><integer>1</integer>
      <key>PayloadIdentifier</key><string>local.brave.policy.prefs</string>
      <key>PayloadUUID</key><string>REPLACE-WITH-uuidgen-2</string>
      <key>PayloadContent</key><dict>
        <key>com.brave.Browser</key><dict>
          <key>Forced</key><array><dict>
            <key>mcx_preference_settings</key><dict>
              <key>ExtensionInstallForcelist</key><array>
                <string>jplgfhpmjnbigmhklmmbgecoobifkmpa;https://clients2.google.com/service/update2/crx</string>
                <!-- more entries -->
              </array>
            </dict>
          </dict></array>
        </dict>
      </dict>
    </dict></array>
  </dict></plist>
  ```
  The script runs `open brave-extensions.mobileconfig` and then `open "x-apple.systempreferences:com.apple.preferences.configurationprofiles"` (URL scheme not verified on 27), and the user clicks Install. To revert: System Settings > General > Device Management, select the profile, click Remove. Also try `sudo profiles remove -identifier local.brave.policy`; I did not verify that `profiles remove` works on macOS 27. ManagedClient writes the managed plist itself and removes it when the profile is removed, which is why this route is reliable.
- **Option B, fully scripted, undocumented by Apple:**
  ```sh
  sudo mkdir -p "/Library/Managed Preferences"
  sudo defaults write "/Library/Managed Preferences/com.brave.Browser" ExtensionInstallForcelist -array \
    "jplgfhpmjnbigmhklmmbgecoobifkmpa;https://clients2.google.com/service/update2/crx" \
    "bgnkhhnnamicmpeenaelnjfhikgbkllg;https://clients2.google.com/service/update2/crx"
  sudo chown root:wheel "/Library/Managed Preferences/com.brave.Browser.plist"
  sudo chmod 644 "/Library/Managed Preferences/com.brave.Browser.plist"
  ```
  Then quit and reopen Brave and check `brave://policy` (Level: Mandatory, Source: Platform). To revert: `sudo rm "/Library/Managed Preferences/com.brave.Browser.plist"` and restart Brave. Brave then uninstalls the force-installed extensions, as the policy definition describes for removed IDs. Brave's own docs use this path, so it is not really "hacking around macOS limits", but it depends on undocumented behavior. Also, cfprefsd caches values, so a reboot or `killall cfprefsd` may be needed before changes show up.
- Chromium only filters off-store forcelist entries on non-managed Macs. Chrome Web Store IDs with the `clients2.google.com` update URL should work on an unmanaged Mac once they are at Mandatory level.
- Cleanup of user-level leftovers: `defaults delete com.brave.Browser ExtensionInstallForcelist`, or `defaults delete com.brave.Browser` to wipe the whole user domain. That domain also holds Brave's normal app preferences.

### Gaps
- **Persistence of a hand-written `/Library/Managed Preferences/com.brave.Browser.plist` on macOS 26/27 without MDM.** I found no authoritative source either way. Commonly reported but unsourced: ManagedClient/mdmclient can rebuild that folder from installed profiles. Test with a reboot.
- I found no first-hand macOS 27 report confirming Brave honors ExtensionInstallForcelist from a local profile. The conclusion comes from Chromium source plus Brave's docs.
- Whether `profiles install` still works from the command line on macOS 27 is unconfirmed. It is widely believed blocked since Big Sur, but I found no source.

## Forcelist value format and exact extension IDs, MV2/MV3 status

### Takeaway
Format: `"<32-char-id>;https://clients2.google.com/service/update2/crx"`, one array string per extension. I downloaded each CRX from the Chrome Web Store update server on 2026-12-05. Five of the six are live and **Manifest V3**. **Cookie AutoDelete is gone from the Chrome Web Store**: the listing page has an empty title and the update server returns HTTP 204, so force-installing it will fail. Leave it out.

| Extension | ID | CWS version (updated) | Manifest | Developer |
|---|---|---|---|---|
| Proton VPN: Fast & Secure | `jplgfhpmjnbigmhklmmbgecoobifkmpa` | 1.3.14 (Dec 4, 2026) | MV3 | Proton AG |
| AdGuard AdBlocker | `bgnkhhnnamicmpeenaelnjfhikgbkllg` | 5.6.2.12 (Dec 2, 2026) | MV3 | Adguard Software Limited |
| Privacy Badger | `pkehgijcmpdhfbdbbnkijodmdjhbjlgp` | 2026.9.15.2 (Oct 9, 2026) | MV3 | Electronic Frontier Foundation |
| Decentraleyes | `ldpochfccmkkmhdbclfhpagapcfdljkj` | 3.0.2 (Aug 8, 2026) | MV3 | Thomas Rientjes |
| DuckDuckGo Search & Tracker Protection | `bkdgflcldnnnapblkhphbgpggdiikppg` | 2026.11.12 (Nov 13, 2026) | MV3 | Duck Duck Go, Inc. |
| Cookie AutoDelete | `fhcgjolkccmbidfldomjliifgaodjagh` | not available | n/a | — |

### Cited Findings
- Format `id;update_url`. The update URL is only used for the first install. Example `…;https://clients2.google.com/service/update2/crx` — [ExtensionInstallForcelist.yaml](https://chromium.googlesource.com/chromium/src/+/main/components/policy/resources/templates/policy_definitions/Extensions/ExtensionInstallForcelist.yaml)
- Listing titles, versions, update dates and developers as in the table — [Proton VPN](https://chromewebstore.google.com/detail/proton-vpn-fast-secure/jplgfhpmjnbigmhklmmbgecoobifkmpa); [AdGuard AdBlocker](https://chromewebstore.google.com/detail/adguard-adblocker/bgnkhhnnamicmpeenaelnjfhikgbkllg); [Privacy Badger](https://chromewebstore.google.com/detail/privacy-badger/pkehgijcmpdhfbdbbnkijodmdjhbjlgp); [Decentraleyes](https://chromewebstore.google.com/detail/decentraleyes/ldpochfccmkkmhdbclfhpagapcfdljkj); [DuckDuckGo Search & Tracker Protection](https://chromewebstore.google.com/detail/duckduckgo-search-tracker/bkdgflcldnnnapblkhphbgpggdiikppg)
- Manifest versions: `manifest_version: 3` in each downloaded CRX's manifest.json. Cookie AutoDelete returned HTTP 204 with no CRX — [CWS update endpoint](https://clients2.google.com/service/update2/crx?response=redirect&prodversion=140.0&acceptformat=crx2,crx3&x=id%3Dfhcgjolkccmbidfldomjliifgaodjagh%26uc) (fetched 2026-12-05)
- The Cookie AutoDelete listing resolves to `/detail/empty-title/fhcgjolkccmbidfldomjliifgaodjagh` with no content — [CWS](https://chromewebstore.google.com/detail/fhcgjolkccmbidfldomjliifgaodjagh)
- Cookie AutoDelete repo: last release v3.8.2 (2022-12-08). The MV3 port PR #1824 "Convert to Manifest V3… (v4.0.0)" was closed **unmerged** on 2026-12-03. Issue #1655 "Chrome disables Cookie-AutoDelete" and #1814 "Is there any hope for future support…" (2026-05) are open — [Cookie-AutoDelete GitHub](https://github.com/Cookie-AutoDelete/Cookie-AutoDelete/pull/1824)
- The old Decentraleyes GitHub repo `Synzvato/decentraleyes` is archived (last push 2019), yet the CWS listing ships 3.0.2 MV3 (Aug 2026) — [GitHub](https://github.com/Synzvato/decentraleyes)
- Privacy Badger is actively developed: release 2026.9.15, repo pushed 2026-12-04 — [EFForg/privacybadger](https://github.com/EFForg/privacybadger/releases)
- Brave keeps best-effort MV2 support for only four extensions it hosts itself: AdGuard, NoScript, uBlock Origin and uMatrix. It may drop them — [Brave blog](https://brave.com/blog/brave-shields-manifest-v3/)
- A Brave beta in June 2026 briefly broke MV2. Brave then confirmed the four still work — [PiunikaWeb Jun 26](https://piunikaweb.com/2026/06/26/latest-brave-beta-manifest-support-drop/); [PiunikaWeb Jun 30](https://piunikaweb.com/2026/06/30/brave-confirms-mv2-extensions-support/). In Aug 2026 Brave reiterated uBlock Origin support — [BetaNews](https://betanews.com/article/firefox-brave-ublock-origin-chrome-edge/)
- In 2026, Brave's MV2 extensions are turned on at brave://settings/extensions/v2, not from the CWS. No Brave staff member confirmed a forcelist ID or update URL for them (Feb 2026) — [Brave Community: Force Manifest V2 uBlock via MDM](https://community.brave.app/t/force-manifest-v2-ublock-via-mdm/)

### Inferences
- All five live IDs are MV3, so Brave's MV2 policy does not affect them. Use the CWS AdGuard AdBlocker (MV3) ID above, not Brave's hosted MV2 AdGuard, which has no confirmed policy ID.
- Suggested Cookie AutoDelete replacement: Brave's built-in per-site "forget me when I close this site" or cookie settings. I did not research or verify this.
- Brave Shields already blocks ads and trackers, so AdGuard, Privacy Badger and DuckDuckGo overlap with it and each other. That is a design choice, not a compatibility issue.

### Gaps
- I did not verify whether Decentraleyes 3.0.2 MV3 still works fully (local CDN injection under MV3).
- I did not check whether Brave's built-in cookie-forgetting feature fully replaces Cookie AutoDelete.
