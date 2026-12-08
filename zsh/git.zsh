alias git_log_commiter_author='git log --pretty=format:"%h %ce %ae"'

# _git_each_repo LABEL STEP [DIR] — run STEP inside every immediate
# subdirectory of DIR that is a git repo. STEP prints a one-line status
# and returns non-zero on failure; failures don't abort the loop.
_git_each_repo() {
  local label="$1" step="$2" root="${3:-.}"
  local total=0 ok=0 fail=0 skipped=0
  local failures=()

  for dir in "$root"/*/; do
    if [[ ! -e "$dir/.git" ]]; then
      skipped=$((skipped + 1))
      continue
    fi
    total=$((total + 1))
    local name="${dir%/}"; name="${name##*/}"
    printf "→ %-32s " "$name"

    if ( cd "$dir" && "$step" ); then
      ok=$((ok + 1))
    else
      failures+=("$name")
      fail=$((fail + 1))
    fi
  done

  echo ""
  echo "── $label: $ok/$total ok, $fail failed, $skipped non-git skipped ──"
  if (( fail > 0 )); then
    echo "Failed repos: ${failures[*]}"
    return 1
  fi
}

_gpr_one() {
  local out
  if ! out=$(git pull --rebase --autostash 2>&1); then
    echo "❌ failed"; return 1
  fi
  [[ "$out" == *"Already up to date"* ]] && echo "○ up to date" || echo "✅ updated"
}

# Pulls first only when behind, so a stale clone doesn't get rejected.
# Uncommitted changes are never committed — they're flagged, not pushed.
_gp_one() {
  local dirty=""
  [[ -n "$(git status --porcelain 2>/dev/null)" ]] && dirty=" (dirty)"

  if ! git symbolic-ref -q HEAD >/dev/null; then
    echo "⚠ detached HEAD, skipped$dirty"; return 0
  fi
  if ! git rev-parse -q --verify '@{u}' >/dev/null 2>&1; then
    echo "⚠ no upstream, skipped$dirty"; return 0
  fi

  git fetch -q 2>/dev/null || { echo "❌ fetch failed"; return 1; }
  local behind ahead
  read -r behind ahead <<< "$(git rev-list --left-right --count '@{u}...HEAD')"

  if (( behind > 0 && ahead > 0 )); then
    git pull --rebase --autostash -q >/dev/null 2>&1 || { echo "❌ rebase failed"; return 1; }
    read -r behind ahead <<< "$(git rev-list --left-right --count '@{u}...HEAD')"
  fi

  if (( ahead == 0 )); then
    echo "○ nothing to push$dirty"; return 0
  fi
  if git push -q >/dev/null 2>&1; then
    echo "⬆ pushed $ahead$dirty"
  else
    echo "❌ push failed"; return 1
  fi
}

_in_git_repo() { git rev-parse --is-inside-work-tree >/dev/null 2>&1; }

# Inside a repo these behave like the oh-my-zsh aliases they replace.
# In a plain folder they run once in every git repo one level down;
# an optional DIR argument picks that folder.
unalias gp gpr gpra 2>/dev/null

function gp {
  if _in_git_repo; then git push "$@"
  else _git_each_repo "push" _gp_one "$@"; fi
}

function gpr {
  if _in_git_repo; then git pull --rebase "$@"
  else _git_each_repo "pull" _gpr_one "$@"; fi
}

function gpra {
  if _in_git_repo; then git pull --rebase --autostash "$@"
  else _git_each_repo "pull" _gpr_one "$@"; fi
}
