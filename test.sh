#!/bin/bash
# Self-check of the settings list parsing. Changes nothing (defaults and sudo are stubbed).
source "$(dirname "$0")/lib.sh"
defaults() { echo "defaults $*"; }
sudo() { printf 'sudo '; "$@"; }
out=$(each_setting write; each_setting delete)
check() { grep -qxF -- "$1" <<<"$out" || { echo "FAIL: $1"; exit 1; }; }
check "defaults write com.apple.dock orientation -string right"
check "defaults write com.apple.dock autohide-delay -float 0"
check "sudo defaults write /var/db/locationd/Library/Preferences/ByHost/com.apple.locationd LocationServicesEnabled -bool false"
check "defaults write com.apple.SetupAssistant LastSeenBuddyBuildVersion -string $(sw_vers -buildVersion)"
check "defaults delete NSGlobalDomain com.apple.mouse.linear"
[ "$(grep -c '^defaults write com.apple.SetupAssistant DidSee' <<<"$out")" = 15 ] || { echo "FAIL: DidSee count"; exit 1; }
plutil -lint -s "$DIR/mac-setup.mobileconfig" || { echo "FAIL: mac-setup.mobileconfig"; exit 1; }
[ "$(plutil -extract brave.tabs.vertical_tabs_enabled raw -o - "$DIR/dotfiles/Library/Application Support/BraveSoftware/Brave-Browser/Chromium Initial Preferences")" = true ] || { echo "FAIL: Brave initial preferences"; exit 1; }
! grep -qE "tccutil reset All|SystemPolicyAllFiles" "$DIR/cleanup.sh" || { echo "FAIL: cleanup resets Full Disk Access"; exit 1; }
echo "OK"
