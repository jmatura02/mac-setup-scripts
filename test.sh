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
check "sudo defaults write /Library/Managed Preferences/com.brave.Browser ExtensionInstallForcelist -array jplgfhpmjnbigmhklmmbgecoobifkmpa;https://clients2.google.com/service/update2/crx bgnkhhnnamicmpeenaelnjfhikgbkllg;https://clients2.google.com/service/update2/crx pkehgijcmpdhfbdbbnkijodmdjhbjlgp;https://clients2.google.com/service/update2/crx ldpochfccmkkmhdbclfhpagapcfdljkj;https://clients2.google.com/service/update2/crx bkdgflcldnnnapblkhphbgpggdiikppg;https://clients2.google.com/service/update2/crx"
check "defaults write com.apple.SetupAssistant LastSeenBuddyBuildVersion -string $(sw_vers -buildVersion)"
check "sudo defaults delete /Library/Managed Preferences/com.brave.Browser ExtensionInstallForcelist"
check "defaults delete NSGlobalDomain com.apple.mouse.linear"
[ "$(grep -c '^defaults write com.apple.SetupAssistant DidSee' <<<"$out")" = 15 ] || { echo "FAIL: DidSee count"; exit 1; }
echo "OK"
