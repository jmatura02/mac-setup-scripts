#!/bin/bash
# Cleanup, install apps, then apply settings and configs. Run bootstrap.sh first (it installs Homebrew).
source "$(dirname "$0")/lib.sh"
"$DIR/cleanup.sh"

log INFO "Installing apps"
brew install "${FORMULAE[@]}"
brew install --cask "${CASKS[@]%%|*}"

"$DIR/refresh.sh"
log INFO "Setup done"
