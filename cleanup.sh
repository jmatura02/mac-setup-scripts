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
  read -rp "Remove these? [y/N] " ok </dev/tty
  if [ "$ok" != y ] && [ "$ok" != Y ]; then log INFO "Aborted"; exit 1; fi
  if command -v claude >/dev/null; then claude plugin marketplace remove ponytail 2>/dev/null || true; fi
  for i in "${items[@]}"; do
    log INFO "Removing ${i#* }"
    case $i in
      cask*) brew uninstall --cask --zap "${i#* }" ;;
      formula*) brew uninstall "${i#* }" ;;
      path*) sudo rm -rf "${i#* }" ;;
    esac
  done
fi

log INFO "Resetting settings"
each_setting delete
killall Dock
log INFO "Cleanup done"
