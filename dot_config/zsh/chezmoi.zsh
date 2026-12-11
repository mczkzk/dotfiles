# ===============================
# Chezmoi
# ===============================

eval "$(chezmoi completion zsh)"

# Aliases
alias cadd='chezmoi add'
alias capply='chezmoi apply'
alias ccd='chezmoi cd'
alias cdiff='chezmoi diff'
alias cvi='chezmoi edit'

# Reads the new text for employer or project names before committing.
# The push hook catches it too, but only after the commit exists and has to be amended.
cpush_commit() {
  git add . || return 1
  if ! git diff --cached --quiet; then
    if [[ "$PUBLIC_REVIEW_SKIP" != "1" ]] && ~/.config/git/public-review.sh --needed "$(git remote get-url origin)"; then
      git diff --cached | ~/.config/git/public-review.sh || return 1
    fi
    git commit -m "update dotfiles" || return 1
  fi
  git push
}

# An app (e.g. Claude Code) rewrote a file chezmoi only partly owns (a modify_ script).
# Applying keeps the app's own keys, so only a change to a key chezmoi owns needs a decision,
# and re-add cannot copy it back into the template. Changes to the app's own keys are listed
# without stopping, so a setting chosen in the app's dialogs is noticed and can be shared later.
# Returns 2 when a shared key was changed in the app: the file is left untouched until that is
# decided, while everything else still syncs, because the change lives only on this machine.
cpush_partly_owned() {
  local file="$1" target="$HOME/$1"
  local state="${XDG_STATE_HOME:-$HOME/.local/state}/cpush"
  mkdir -p "$state/empty" || return 1
  local result
  # Rendering into an empty folder leaves only the keys chezmoi owns
  result=$(python3 - "$target" =(chezmoi cat "$target") \
      =(chezmoi cat --destination "$state/empty" "$state/empty/$file") "$state/${file//\//_}.json" <<'EOF'
import json, sys
home = json.load(open(sys.argv[1]))
want = json.load(open(sys.argv[2]))
owned = set(json.load(open(sys.argv[3])))
snapshot = sys.argv[4]
try:
    last = json.load(open(snapshot))
except (OSError, ValueError):
    last = None
# Applying copies every key chezmoi does not own unchanged, so any difference is a key chezmoi owns.
# It needs a decision only if the app changed it since the last sync; otherwise the repository did.
differs = sorted(k for k in set(home) | set(want) if home.get(k) != want.get(k))
by_app = [k for k in differs if last is None or home.get(k) != last.get(k)]
if by_app:
    missing = object()
    def short(v):
        text = "(none)" if v is missing else json.dumps(v, ensure_ascii=False)
        return text if len(text) <= 70 else text[:67] + "..."
    # Point at the property that changed, so a long key like enabledPlugins shows what to copy
    def diff(path, mine, theirs):
        if isinstance(mine, dict) and isinstance(theirs, dict):
            for k in sorted(set(mine) | set(theirs)):
                a, b = mine.get(k, missing), theirs.get(k, missing)
                if a != b:
                    yield from diff(f"{path}.{k}", a, b)
        elif isinstance(mine, list) and isinstance(theirs, list):
            only_mine = ", ".join(short(x) for x in mine if x not in theirs)
            only_theirs = ", ".join(short(x) for x in theirs if x not in mine)
            if not (only_mine or only_theirs):
                yield f"{path}: same items in a different order"
            else:
                yield f"{path}: only on this machine {only_mine or '(none)'} / only in repository {only_theirs or '(none)'}"
        else:
            yield f"{path}: this machine {short(mine)} / repository {short(theirs)}"
    for k in by_app:
        for line in diff(k, home.get(k, missing), want.get(k, missing)):
            print("OWNED " + line)
    sys.exit()
def flat(d):
    out = {}
    for k, v in d.items():
        if isinstance(v, dict) and v:
            out.update({f"{k}.{k2}": v2 for k2, v2 in v.items()})
        else:
            out[k] = v
    return out
before = flat({k: v for k, v in (last or {}).items() if k not in owned})
now = flat({k: v for k, v in home.items() if k not in owned})
print("REPO " + " ".join(differs))
print("LOCAL " + " ".join(sorted(k for k in set(before) | set(now) if before.get(k) != now.get(k))))
# What the file holds after the apply below, to tell next time who changed what
json.dump(want, open(snapshot, "w"), indent=2)
EOF
  ) || { echo "could not compare: $file"; return 1; }

  if [[ "$result" == OWNED* ]]; then
    echo "SHARED KEYS CHANGED in $file (left as is until you decide; everything else still syncs):"
    print -r -- "${result//OWNED /  }"
    echo "  keep the new values:  copy them into the template that $(basename "$(chezmoi source-path "$target")") reads"
    echo "  discard them:         chezmoi apply ~/$file"
    return 2
  fi
  local line repo_changed local_changed
  for line in "${(@f)result}"; do
    case "$line" in
      REPO*) repo_changed="${line#REPO}" ;;
      LOCAL*) local_changed="${line#LOCAL}" ;;
    esac
  done
  if [[ -n "${repo_changed// }" ]]; then
    echo "from the repository, applied to $file:$repo_changed"
  fi
  if [[ -n "${local_changed// }" ]]; then
    echo "this machine only, changed in $file:$local_changed"
    echo "  to share one with every machine, add it to the template"
  fi
  chezmoi apply "$target"
}

# Pull and apply. A file chezmoi only partly owns is checked first, because a plain apply
# would silently reset a shared key that was changed from inside the app.
cupdate() {
  chezmoi git -- pull --autostash --rebase || return 1
  local line file has_conflict=0
  local -a targets
  for line in "${(@f)$(chezmoi status 2>/dev/null)}"; do
    file="${${line[3,-1]}## }"
    [[ -n "$file" ]] || continue
    if [[ "$(basename "$(chezmoi source-path "$HOME/$file" 2>/dev/null)")" == modify_* ]]; then
      cpush_partly_owned "$file"
      # An arithmetic test as the last command would end the loop with failure on a pending (2) result
      if (( $? == 1 )); then has_conflict=1; fi
    else
      targets+=("$HOME/$file")
    fi
  done
  (( has_conflict )) && return 1
  (( ${#targets} )) && chezmoi apply "${targets[@]}"
  return 0
}

# Sync and push: auto-detect which side changed per file
cpush() {
  local src="$(chezmoi source-path)"
  local status_output
  status_output=$(chezmoi status 2>/dev/null)

  if [[ -z "$status_output" ]]; then
    cd "$src" && cpush_commit
    return
  fi

  # col1: home changed, col2: source changed (apply effect)
  local has_conflict=0
  echo "$status_output" | while IFS= read -r line; do
    local col1="${line[1]}" col2="${line[2]}" file="${line[3,-1]}"
    file="${file## }"
    if [[ "$(basename "$(chezmoi source-path "$HOME/$file" 2>/dev/null)")" == modify_* ]]; then
      cpush_partly_owned "$file"
      # An arithmetic test as the last command would end the loop with failure on a pending (2) result
      if (( $? == 1 )); then has_conflict=1; fi
    elif [[ "$col1" != " " && "$col2" != " " ]]; then
      # Opening a merge editor here does not work because the loop reads from a pipe, not the keyboard
      echo "BOTH: $file"
      echo "  keep home version:   chezmoi re-add ~/$file"
      echo "  keep source version: chezmoi apply ~/$file"
      echo "  then run cpush again"
      has_conflict=1
    elif [[ "$col2" != " " ]]; then
      echo "source -> home: $file"
      chezmoi apply "$HOME/$file"
    elif [[ "$col1" != " " ]]; then
      echo "home -> source: $file"
      chezmoi re-add "$HOME/$file"
    fi
  done || return 1

  # Stop before committing so a half-synced state is not pushed
  (( has_conflict )) && return 1

  cd "$src" && cpush_commit
}
