#!/bin/bash
set -e

# When invoked via `curl ... | bash`, the script body lives on stdin.
# Child processes (brew, gem, git) inherit that stdin and can swallow the
# rest of the script when they read input — causing the installer to exit
# early after the first heavy `brew install`. Re-exec from a temp file so
# stdin is detached from the script source.
if [ -z "${BASH_SOURCE[0]:-}" ] && [ ! -t 0 ]; then
  tmp=$(mktemp /tmp/lingti-install.XXXXXX)
  cat > "$tmp"
  trap "rm -f '$tmp'" EXIT
  if (: < /dev/tty) 2>/dev/null; then
    bash -e "$tmp" "$@" < /dev/tty
  else
    bash -e "$tmp" "$@" < /dev/null
  fi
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

# Only force NONINTERACTIVE for packages. Homebrew itself may need a sudo prompt.
export HOMEBREW_ASK=
export HOMEBREW_NO_ENV_HINTS=1
export HOMEBREW_NO_INSTALL_CLEANUP=1
export HOMEBREW_NO_AUTO_UPDATE=1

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
  info "Installing Homebrew (may prompt for sudo password)..."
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
      if [ "$(id -u)" = 0 ]; then
        apt-get install -y "$pkg"
      else
        sudo apt-get install -y "$pkg"
      fi
    elif homebrew_usable; then
      info "Installing $pkg..."
      command_exists brew || install_homebrew
      NONINTERACTIVE=1 brew install "$pkg"
    else
      SKIPPED_PKGS="$SKIPPED_PKGS $pkg"
    fi
  fi
}

# Vibe allocates the next available port starting at 8669. Only try its own
# loopback listeners and verify HTTPS before routing downloads through one.
detect_vibe() {
  [ -z "${http_proxy:-}${HTTP_PROXY:-}${https_proxy:-}${HTTPS_PROXY:-}${all_proxy:-}${ALL_PROXY:-}" ] || return 0
  command_exists ss || return 0
  local addr
  for addr in $(ss -H -lntp 2>/dev/null | awk '/"lingti-vibe"/ && $4 ~ /^127[.]0[.]0[.]1:86(69|[789][0-9])$/ {print $4}' | sort -u); do
    if curl -fsS --proxy "http://$addr" --noproxy "" --max-time 5 -o /dev/null \
        "$REPO/info/refs?service=git-upload-pack" 2>/dev/null; then
      info "Using Lingti Vibe at $addr for installation"
      export http_proxy="http://$addr" https_proxy="http://$addr"
      export HTTP_PROXY="$http_proxy" HTTPS_PROXY="$https_proxy"
      export no_proxy="${no_proxy:-${NO_PROXY:-localhost,127.0.0.1,::1}}"
      export NO_PROXY="$no_proxy"
      break
    fi
  done
}

checkout() {
  if [ -f "$INSTALL_DIR/Rakefile" ] && [ -f "$INSTALL_DIR/zsh/zshrc" ]; then
    info "Reusing $INSTALL_DIR"
    cd "$INSTALL_DIR"
    # Update only a clean, official main checkout. Leave development trees alone.
    if [ -d .git ] && [ "$(git remote get-url origin)" = "$REPO" ] &&
       [ "$(git symbolic-ref --short -q HEAD)" = main ] && git diff --quiet HEAD --; then
      git pull --ff-only origin main
    fi
  else
    info "Cloning lingti-code..."
    # git clone refuses a nonempty destination. Never delete user files.
    git clone --depth=1 "$REPO" "$INSTALL_DIR"
    cd "$INSTALL_DIR"
  fi
}

install_lingti() (
  detect_vibe
  export GIT_HTTP_LOW_SPEED_LIMIT="${GIT_HTTP_LOW_SPEED_LIMIT:-1}"
  export GIT_HTTP_LOW_SPEED_TIME="${GIT_HTTP_LOW_SPEED_TIME:-30}"
  checkout
  if [ "$(uname)" = Linux ]; then
    if [ ! -f lib/install-linux.sh ]; then
      echo "Missing lib/install-linux.sh. Update $INSTALL_DIR and retry." >&2
      exit 1
    fi
    bash lib/install-linux.sh
    export PATH="$HOME/.local/bin:$PATH"
  elif ! command_exists rake; then
    info "Installing rake..."
    gem install rake --no-document
  fi
  rake install
  [ -s "$HOME/.zshrc" ] || { echo "Lingti: missing ~/.zshrc" >&2; exit 1; }
)

# --- Main ---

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

install_lingti
success "Installation complete!"
if [ -t 0 ] && [ -t 1 ]; then
  exec zsh -l
fi
