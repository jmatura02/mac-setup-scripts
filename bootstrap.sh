#!/bin/bash
# curl -fsSL https://raw.githubusercontent.com/jmatura02/mac-setup-scripts/main/bootstrap.sh | bash
# Asks for your repo, clones it to ~/mac-setup, and stops.
set -eEuo pipefail
log() { echo "$(date '+%Y-%m-%d %H:%M:%S') $*"; }
trap 'log ERROR "$BASH_COMMAND"' ERR

main() { # wrapped so the whole script is read before stdin is touched
  local dir=$HOME/mac-setup repo
  if [ -d "$dir/.git" ]; then
    log INFO "Repo already at $dir"
  else
    read -rp "Git repo (local path or URL): " repo </dev/tty
    repo=${repo/#\~/$HOME}
    sudo -v
    # /usr/bin/git is a stub until Command Line Tools exist; the Homebrew installer adds them.
    if [ ! -x /opt/homebrew/bin/brew ]; then
      log INFO "Installing Homebrew"
      NONINTERACTIVE=1 /bin/bash -c "$(curl -fsSL https://raw.githubusercontent.com/Homebrew/install/HEAD/install.sh)" </dev/null
    fi
    log INFO "Cloning $repo"
    git clone "$repo" "$dir"
  fi
  log INFO "Next: $dir/setup.sh"
}
main
