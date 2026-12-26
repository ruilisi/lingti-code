#!/usr/bin/env bash
# Debian / Ubuntu. Prefer system packages, but also support unprivileged SSH
# installs on hosts that already have the basic shell tools.
set -eo pipefail
export PATH="$HOME/.local/bin:$PATH"
packages=()
command -v ruby >/dev/null || packages+=(ruby)
command -v rake >/dev/null || packages+=(rake)
command -v nvim >/dev/null || packages+=(neovim)
[ "${#packages[@]}" -gt 0 ] || exit 0

if [ "$(id -u)" = 0 ]; then
  exec apt-get install -y --no-install-recommends "${packages[@]}"
elif sudo -n true 2>/dev/null || [ -t 0 ]; then
  exec sudo apt-get install -y --no-install-recommends "${packages[@]}"
fi

echo "No interactive sudo. Installing ${packages[*]} under ~/.local."
root="$HOME/.local/share/lingti/debs"
mkdir -p "$root" "$HOME/.local/bin"
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
cd "$tmp"
# Use the host's authenticated apt indexes and dependency resolver. Do not
# run maintainer scripts or add unpacked libraries to the user's global PATH.
apt-get -s --no-install-recommends install "${packages[@]}" |
  awk '/^Inst / {print $2}' | xargs -r apt-get download
for deb in ./*.deb; do dpkg-deb -x "$deb" "$root"; done

for cmd in ruby rake nvim; do
  command -v "$cmd" >/dev/null && continue
  launcher="$HOME/.local/bin/$cmd"
  if [ -e "$launcher" ] || [ -L "$launcher" ]; then
    echo "Refusing to overwrite $launcher" >&2
    exit 1
  fi
  cat > "$launcher" <<'LAUNCH'
#!/usr/bin/env bash
base="$HOME/.local/share/lingti/debs/usr"
libs=("$base"/lib/*-linux-gnu*)
export LD_LIBRARY_PATH="${libs[0]}${LD_LIBRARY_PATH:+:$LD_LIBRARY_PATH}"
case "${0##*/}" in
  nvim) exec "$base/bin/nvim" "$@" ;;
  ruby|rake)
    paths=("$base"/lib/ruby/{vendor_ruby,[0-9]*} "${libs[0]}"/ruby/[0-9]*)
    export RUBYLIB="$(IFS=:; echo "${paths[*]}")${RUBYLIB:+:$RUBYLIB}"
    export GEM_PATH="$base/share/rubygems-integration/all${GEM_PATH:+:$GEM_PATH}"
    if [[ "${0##*/}" = rake ]]; then set -- "$base/bin/rake" "$@"; fi
    if [ -x "$base/bin/ruby" ]; then exec "$base/bin/ruby" "$@"; fi
    exec /usr/bin/ruby "$@"
    ;;
esac
LAUNCH
  chmod +x "$launcher"
  "$launcher" --version
done
