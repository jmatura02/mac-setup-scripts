# Shared by setup.sh, refresh.sh, cleanup.sh. Bash 3.2 (macOS /bin/bash).
set -eEuo pipefail
DIR=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)
log() { echo "$(date '+%Y-%m-%d %H:%M:%S') $*"; }
trap 'log ERROR "$BASH_COMMAND"' ERR
if [ -x /opt/homebrew/bin/brew ]; then eval "$(/opt/homebrew/bin/brew shellenv)"; fi

FORMULAE=(git neovim defaultbrowser)
# cask|path of a hand-installed copy to remove in cleanup
CASKS=(
  "brave-browser|/Applications/Brave Browser.app"
  "proton-mail|/Applications/Proton Mail.app"
  "claude-code|$HOME/.local/bin/claude"
)

# The settings list: domain|key|type value. setup writes it, cleanup deletes it.
# Domains starting with / are written with sudo.
SETTINGS=(
  "com.apple.dock|orientation|-string right"
  "com.apple.dock|autohide|-bool true"
  "com.apple.dock|autohide-delay|-float 0"
  "com.apple.dock|autohide-time-modifier|-float 0"
  "NSGlobalDomain|com.apple.mouse.linear|-bool true"
  "/var/db/locationd/Library/Preferences/ByHost/com.apple.locationd|LocationServicesEnabled|-bool false"
  "/Library/Managed Preferences/com.brave.Browser|ExtensionInstallForcelist|-array
    jplgfhpmjnbigmhklmmbgecoobifkmpa;https://clients2.google.com/service/update2/crx
    bgnkhhnnamicmpeenaelnjfhikgbkllg;https://clients2.google.com/service/update2/crx
    pkehgijcmpdhfbdbbnkijodmdjhbjlgp;https://clients2.google.com/service/update2/crx
    ldpochfccmkkmhdbclfhpagapcfdljkj;https://clients2.google.com/service/update2/crx
    bkdgflcldnnnapblkhphbgpggdiikppg;https://clients2.google.com/service/update2/crx"
)
# Setup Assistant screens (best effort, see README). Version stamps use the running macOS.
for k in Accessibility ActivationLock AppearanceSetup ApplePaySetup AppStore CloudSetup \
  iCloudLoginForStorageServices LockdownMode Privacy ScreenTime SiriSetup SyncSetup \
  SyncSetup2 TermsOfAddress TouchIDSetup; do
  SETTINGS+=("com.apple.SetupAssistant|DidSee$k|-bool true")
done
for k in Cloud Siri Intelligence Diagnostics AgeRangeSelection GlassTintUpsell \
  iCloudStorageServices Sync; do
  SETTINGS+=("com.apple.SetupAssistant|LastSeen${k}ProductVersion|-string $(sw_vers -productVersion)")
done
SETTINGS+=("com.apple.SetupAssistant|LastSeenBuddyBuildVersion|-string $(sw_vers -buildVersion)")

# $1 = write | delete
each_setting() {
  local s d k v sudo
  for s in "${SETTINGS[@]}"; do
    d=${s%%|*}; s=${s#*|}; k=${s%%|*}; v=${s#*|}
    sudo=; if [[ $d == /* ]]; then sudo=sudo; fi
    if [ "$1" = write ]; then
      $sudo defaults write "$d" "$k" $v # $v unquoted: splits type and values
    else
      $sudo defaults delete "$d" "$k" 2>/dev/null || true
    fi
  done
}

install_brew() {
  if ! command -v brew >/dev/null; then
    log INFO "Installing Homebrew"
    NONINTERACTIVE=1 /bin/bash -c "$(curl -fsSL https://raw.githubusercontent.com/Homebrew/install/HEAD/install.sh)" </dev/null
    eval "$(/opt/homebrew/bin/brew shellenv)"
  fi
}
