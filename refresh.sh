#!/bin/bash
# Pull the repo, then re-apply settings and configs. Installs nothing.
source "$(dirname "$0")/lib.sh"
if [ "${1:-}" != pulled ]; then
  log INFO "Pulling repo"
  git -C "$DIR" pull --ff-only
  exec "$DIR/refresh.sh" pulled # re-run the pulled version
fi
sudo -v

log INFO "Applying settings"
each_setting write
defaults delete ~/Library/Preferences/com.apple.systempreferences AttentionPrefBundleIDs 2>/dev/null || true
defaults delete com.apple.loginwindow MiniBuddyLaunch 2>/dev/null || true
defaults delete com.apple.loginwindow MiniBuddyLaunchCount 2>/dev/null || true
sudo killall locationd 2>/dev/null || true
killall Dock

if ! sudo profiles list -all 2>/dev/null | grep -q local.mac-setup.brave; then
  log INFO "Opening Brave extensions profile (install it in System Settings > General > Device Management)"
  open "$DIR/brave.mobileconfig"
fi

log INFO "Copying dotfiles"
cp -R "$DIR/dotfiles/." "$HOME/"

if command -v defaultbrowser >/dev/null && ! defaultbrowser | grep -q '^\* browser'; then
  log INFO "Setting Brave as default browser (confirm the macOS dialog)"
  defaultbrowser browser
fi
log INFO "Refresh done. Log out and back in for mouse acceleration"
