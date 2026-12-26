#!/usr/bin/env bash
# Offline bootstrap regression tests. No sudo, network or real dotfiles.
set -eu
cd "$(dirname "$0")/.."
HOME=$(mktemp -d)
export HOME
trap 'rm -rf "$HOME"' EXIT
export PATH="$HOME/bin:/usr/bin:/bin"
mkdir -p "$HOME/bin" "$HOME/.lingti/zsh" "$HOME/.lingti/lib"
touch "$HOME/.lingti/Rakefile" "$HOME/.lingti/zsh/zshrc" "$HOME/.lingti/lib/install-linux.sh"
unset http_proxy https_proxy all_proxy HTTP_PROXY HTTPS_PROXY ALL_PROXY
for cmd in git fc-cache zsh tmux; do ln -s "$(type -P true)" "$HOME/bin/$cmd"; done
printf '#!/bin/sh\necho Linux\n' >"$HOME/bin/uname"
cat >"$HOME/bin/ss" <<'MOCK'
#!/bin/sh
echo 'LISTEN 0 128 127.0.0.1:8668 *:* users:(("other",pid=1))'
echo 'LISTEN 0 128 127.0.0.1:8669 *:* users:(("lingti-vibe",pid=2))'
echo 'LISTEN 0 128 127.0.0.1:8670 *:* users:(("lingti-vibe",pid=2))'
MOCK
cat >"$HOME/bin/curl" <<'MOCK'
#!/bin/sh
echo "$*" >> "$HOME/probes"
case "$*" in *127.0.0.1:8670*) exit 0 ;; *) exit 1 ;; esac
MOCK
cat >"$HOME/bin/rake" <<'MOCK'
#!/bin/sh
echo "$1 $https_proxy" >> "$HOME/calls"
echo configured >"$HOME/.zshrc"
exit "${FAIL:-0}"
MOCK
chmod +x "$HOME/bin/"{rake,curl,uname,ss}

bash install.sh </dev/null >"$HOME/log"
grep -qx 'install http://127.0.0.1:8670' "$HOME/calls"
test "$(wc -l < "$HOME/probes")" -eq 2
https_proxy=http://my.proxy bash install.sh </dev/null >"$HOME/log"
grep -qx 'install http://my.proxy' "$HOME/calls"
test "$(wc -l < "$HOME/probes")" -eq 2
# The piped body is re-executed after the original set -e has already run.
code=0
cat install.sh | FAIL=42 bash >"$HOME/log" || code=$?
test "$code" = 42
if grep -q 'Installation complete' "$HOME/log"; then exit 1; fi
echo 'Bootstrap tests passed'
