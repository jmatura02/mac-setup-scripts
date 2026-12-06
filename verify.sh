#!/bin/bash
# Checks that settings took effect, by asking the system, not by reading our config. Changes nothing.
source "$(dirname "$0")/lib.sh"
trap - ERR
fails=0
check() { # $1 = name, rest = command that succeeds when the setting works
  local name=$1; shift
  if "$@" &>/dev/null; then log INFO "PASS $name"; else log ERROR "FAIL $name"; fails=$((fails + 1)); fi
}
# The value an app reads for domain $1 key $2 (managed values included, which `defaults read` skips),
# followed by "forced" when a profile locks it.
pref() {
  osascript -l JavaScript -e 'function run(a) { ObjC.import("Foundation");
    var d = $.NSUserDefaults.alloc.initWithSuiteName(a[0]), v = d.objectForKey(a[1]);
    return v.isNil() ? "unset" : ObjC.deepUnwrap(v) + (d.objectIsForcedForKey(a[1]) ? " forced" : "") }' "$1" "$2"
}
forced() { [ "$(pref "$1" "$2")" = "$3 forced" ]; } # $1 domain, $2 key, $3 value

# Live state, reported by the service itself
fw=/usr/libexec/ApplicationFirewall/socketfilterfw
check "firewall on" grep -q "is enabled" <<<"$($fw --getglobalstate)"
check "stealth mode on" grep -q "is on" <<<"$($fw --getstealthmode)"
check "password right after sleep" grep -q immediate <<<"$(sysadminctl -screenLock status 2>&1)"
check "AirDrop off" [ "$(pref com.apple.sharingd DiscoverableMode)" = Off ]
check "ChatGPT integration unavailable" grep -q "unavailable = 1" <<<"$(defaults read com.apple.generativepartnerservicesettings AllLLMUISettings)"

# Settings macOS derived from the restrictions, in the domain each feature reads
check "Apple Intelligence restricted" forced com.apple.applicationaccess _isAppleIntelligenceRestricted true
check "Siri off" forced com.apple.ironwood.support "Assistant Allowed" false
check "Siri server logging off" forced com.apple.assistant.managedconfiguration allowSiriServerLogging false
check "Spotlight web results off" forced com.apple.Spotlight parsecEnabled false
check "personalised ads off" forced com.apple.AdLib allowApplePersonalizedAdvertising false
check "diagnostics off" forced com.apple.SubmitDiagInfo AutoSubmit false
check "Handoff off" forced com.apple.coreservices.useractivityd ActivityAdvertisingAllowed false
check "Universal Clipboard off" forced com.apple.coreservices.useractivityd ClipboardSharingEnabled false
check "Universal Control off" forced com.apple.universalcontrol Disable true
check "AirPlay receiver off" forced com.apple.airplay.security ReceiverDisabled true
check "Image Playground iCloud off" forced com.apple.icloud.managed DisableImagePlaygroundiCloudSetting true

for k in BraveP3AEnabled MetricsReportingEnabled BraveStatsPingEnabled BraveWebDiscoveryEnabled; do
  check "Brave $k off" forced com.brave.Browser $k false
done

brave="$HOME/Library/Application Support/BraveSoftware/Brave-Browser/Default"
# Copied from the initial preferences dotfile when Brave creates the profile
check "Brave vertical tabs on" [ "$(plutil -extract brave.tabs.vertical_tabs_enabled raw -o - "$brave/Preferences")" = true ]

# Brave extensions from the profile's forcelist
for id in $(grep -o '[a-p]\{32\};' "$DIR/mac-setup.mobileconfig" | tr -d ';'); do
  check "Brave extension $id installed" test -d "$brave/Extensions/$id"
done
[ "$fails" = 0 ] || exit 1
