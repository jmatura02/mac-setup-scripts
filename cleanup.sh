#!/bin/bash
# Put the Mac back to stock: remove apps on the install list, reset the settings list.
source "$(dirname "$0")/lib.sh"
sudo -v

items=()
for c in "${CASKS[@]}"; do
  if brew list --cask "${c%%|*}" &>/dev/null; then items+=("cask ${c%%|*}")
  elif [ -e "${c#*|}" ]; then items+=("path ${c#*|}"); fi
done
for f in "${FORMULAE[@]}"; do
  if brew list --formula "$f" &>/dev/null; then items+=("formula $f"); fi
done

if [ ${#items[@]} -gt 0 ]; then
  log INFO "Will remove:"
  printf '  %s\n' "${items[@]}"
  # zap gets EPERM on protected app data without Full Disk Access, which also guards the system TCC dir.
  if ! ls /Library/Application\ Support/com.apple.TCC &>/dev/null; then
    log ERROR "Give your terminal Full Disk Access (System Settings > Privacy & Security), reopen it, run again"
    exit 1
  fi
  read -rp "Remove these and their app data? [y/N] " ok </dev/tty
  if [ "$ok" != y ] && [ "$ok" != Y ]; then log INFO "Aborted"; exit 1; fi
  for c in "${CASKS[@]}"; do pkill -9 -f "^${c#*|}/" || true; done # quit apps so they stop writing their data
  for i in "${items[@]}"; do
    log INFO "Removing ${i#* }"
    case $i in
      cask*) brew uninstall --cask --zap --force "${i#* }" ;; # --force: re-run after a half-done uninstall
      formula*) brew uninstall "${i#* }" ;;
      path*) sudo rm -rf "${i#* }" ;;
    esac
  done
fi

log INFO "Resetting settings"
each_setting delete
# App permissions back to "ask". Not "All": that also deletes the terminal's Full Disk Access, even without sudo.
for s in Accessibility AddressBook AppleEvents BluetoothAlways Calendar Camera DeveloperTool FocusStatus ListenEvent \
  MediaLibrary Microphone Pasteboard Photos PostEvent Reminders RemoteDesktop ScreenCapture SpeechRecognition \
  SystemPolicyAppBundles SystemPolicyAppData SystemPolicyDesktopFolder SystemPolicyDocumentsFolder \
  SystemPolicyDownloadsFolder SystemPolicyNetworkVolumes SystemPolicyRemovableVolumes SystemPolicySysAdminFiles; do
  tccutil reset "$s" >/dev/null
done
if sudo profiles list -all | grep -qE 'local\.mac-setup[[:space:]]*$'; then
  sudo profiles remove -identifier local.mac-setup
fi
killall Dock
log INFO "Cleanup done"
