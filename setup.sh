#!/bin/bash
# Cleanup, install apps, then apply settings and configs.
source "$(dirname "$0")/lib.sh"
sudo -v
install_brew
"$DIR/cleanup.sh"

log INFO "Installing apps"
brew install "${FORMULAE[@]}"
brew install --cask "${CASKS[@]%%|*}"

log INFO "Installing ponytail plugin"
claude plugin marketplace add DietrichGebert/ponytail
claude plugin install ponytail@ponytail

"$DIR/refresh.sh"
log INFO "Setup done"
