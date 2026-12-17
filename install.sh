#!/bin/bash
set -e

# When invoked via `curl ... | bash`, the script body lives on stdin.
# Child processes (brew, gem, git) inherit that stdin and can swallow the
# rest of the script when they read input — causing the installer to exit
# early after the first heavy `brew install`. Re-exec from a temp file so
# stdin is detached from the script source.
if [ -z "$LINGTI_INSTALL_REEXEC" ] && [ ! -t 0 ]; then
  tmp=$(mktemp /tmp/lingti-install.XXXXXX)
  cat > "$tmp"
  trap "rm -f '$tmp'" EXIT
  LINGTI_INSTALL_REEXEC=1 bash "$tmp" "$@" < /dev/tty
  exit $?
fi

# Homebrew is Apple Silicon only since 2026-09; a Rosetta shell reports x86_64
# and both its installer and brew itself refuse to run there.
if [ "$(uname)" = "Darwin" ] && [ "$(uname -m)" != "arm64" ] &&
  [ "$(sysctl -n hw.optional.arm64 2>/dev/null)" = "1" ] && [ -z "$LINGTI_INSTALL_NATIVE" ]; then
  echo "lingti-code: this shell runs under Rosetta, restarting the installer as arm64"
  LINGTI_INSTALL_NATIVE=1 exec arch -arm64 /bin/bash "$0" "$@"
fi

REPO="https://github.com/ruilisi/lingti-code.git"
INSTALL_DIR="$HOME/.lingti"

# Suppress every interactive Homebrew prompt in this install run and all
# sub-processes rake spawns. `HOMEBREW_ASK=` is the main offender —
# recent brew versions prompt "Do you want to proceed? [y/n]" for any
# multi-formula install when it's set to a truthy value (default behavior
# on fresh macOS Monterey+). `NO_ENV_HINTS`/`NO_INSTALL_CLEANUP`/
# `NO_AUTO_UPDATE` cut noise and small decision prompts; `NONINTERACTIVE`
# also makes the Homebrew installer (invoked via curl later) skip its
# "press RETURN to continue" dialog.
export HOMEBREW_ASK=
export HOMEBREW_NO_ENV_HINTS=1
export HOMEBREW_NO_INSTALL_CLEANUP=1
export HOMEBREW_NO_AUTO_UPDATE=1
export NONINTERACTIVE=1

# Colors
GREEN='\033[0;32m'
BLUE='\033[0;34m'
YELLOW='\033[0;33m'
BOLD='\033[1m'
RESET='\033[0m'

info() { echo -e "${BLUE}==>${RESET} ${BOLD}$1${RESET}"; }
warn() { echo -e "${YELLOW}==>${RESET} ${BOLD}$1${RESET}"; }
success() { echo -e "${GREEN}==>${RESET} ${BOLD}$1${RESET}"; }

command_exists() { command -v "$1" &>/dev/null; }

install_homebrew() {
  info "Installing Homebrew (will prompt for sudo password)..."
  /bin/bash -c "$(curl -fsSL https://raw.githubusercontent.com/Homebrew/install/HEAD/install.sh)"

  # brew isn't on PATH yet — locate it and source shellenv for this shell.
  local brew_bin
  for brew_bin in /opt/homebrew/bin/brew /usr/local/bin/brew; do
    if [ -x "$brew_bin" ]; then
      eval "$("$brew_bin" shellenv)"
      break
    fi
  done

  if ! command_exists brew; then
    echo "Homebrew install completed but brew is still not on PATH. Aborting."
    exit 1
  fi
}

homebrew_usable() {
  command_exists brew || [ "$(uname -m)" = "arm64" ]
}

install_pkg() {
  local pkg="$1" cmd="${2:-$1}"
  if ! command_exists "$cmd"; then
    if [ "$(uname)" != "Darwin" ]; then
      info "Installing $pkg..."
      sudo apt install -y "$pkg"
    elif homebrew_usable; then
      info "Installing $pkg..."
      command_exists brew || install_homebrew
      brew install "$pkg"
    else
      SKIPPED_PKGS="$SKIPPED_PKGS $pkg"
    fi
  fi
}

# --- Main ---

if [ -d "$INSTALL_DIR" ] && [ -f "$INSTALL_DIR/Rakefile" ]; then
  echo "Lingti is already installed at $INSTALL_DIR"
  exit 0
elif [ -d "$INSTALL_DIR" ]; then
  echo "Found empty or incomplete $INSTALL_DIR, removing and reinstalling..."
  rm -rf "$INSTALL_DIR"
fi

info "Installing dependencies..."
install_pkg fontconfig fc-cache
for tool in zsh git tmux; do
  install_pkg "$tool"
done

if [ -n "$SKIPPED_PKGS" ]; then
  warn "Intel Mac without Homebrew: Homebrew no longer installs on Intel, skipped:$SKIPPED_PKGS"
  for tool in zsh git; do
    if ! command_exists "$tool"; then
      echo "$tool is required. Install it (git: xcode-select --install) and re-run."
      exit 1
    fi
  done
  warn "Continuing without them; MacPorts (https://www.macports.org) can provide them later."
fi

if ! command_exists rake; then
  info "Installing rake..."
  gem install rake --no-document
fi

info "Cloning lingti-code..."
git clone --depth=1 "$REPO" "$INSTALL_DIR"
cd "$INSTALL_DIR"

rake install

success "Installation complete! Restarting shell..."
exec zsh
