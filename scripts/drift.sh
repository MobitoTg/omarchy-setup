#!/usr/bin/env bash
# Read-only checks. Changes nothing.
#
#   scripts/drift.sh [bootstrap options]   what bootstrap.sh would change on this machine
#   scripts/drift.sh --scan-repo           look for secrets and private details in the repo
#
# Drift reuses bootstrap.sh --dry-run, so the two can't disagree.
#
# --scan-repo greps every file in the working tree (tracked or not, except
# what .gitignore excludes) and every file in every commit, lists binary files
# it can't read, and checks commit author and committer emails. It is a lint,
# not a guarantee: run a dedicated scanner (gitleaks, trufflehog) before
# publishing anything.
set -euo pipefail

REPO=$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd -P)

scan_repo() {
  cd "$REPO"
  # Generic on purpose. Your own hostnames, names or addresses go in a local
  # denylist outside the repo, one extended regex per line.
  local denylist="$HOME/.config/omarchy-setup/scan-denylist"
  local patterns=(
    '\b([0-9]{1,3}\.){3}[0-9]{1,3}\b'                           # IPv4
    '\b([0-9a-fA-F]{2}:){5}[0-9a-fA-F]{2}\b'                    # MAC
    '\.ts\.net\b|tail[n]et|tailscale up .*--(auth|login)'           # Tailscale network names
    '[A-Za-z0-9._%+-]+@[A-Za-z0-9.-]+\.[A-Za-z]{2,}'             # email
    '(api[_-]?key|secret|token|passw(or)?d|authkey)[[:space:]]*[:=]'
    'BEGIN [A-Z ]*PRIVATE KEY|ssh-(rsa|ed25519|dss|ecdsa)[a-z0-9-]* AAAA'
    'serial[[:space:]]*(number|no)'
  )
  if [[ -f $denylist ]]; then
    while IFS= read -r p; do [[ -n $p && $p != \#* ]] && patterns+=("$p"); done <"$denylist"
  fi
  # Public by design: GitHub noreply addresses, the commit trailer address and
  # example.com. Only these addresses are removed before re-matching a line, so
  # a line that also holds anything else is still reported.
  local allow='[A-Za-z0-9._%+-]+@users\.noreply\.github\.com|noreply@anthropic\.com|[A-Za-z0-9._%+-]+@example\.(com|org)'
  local hits=0 p out revs=()
  if git rev-parse -q --verify HEAD >/dev/null; then
    mapfile -t revs < <(git rev-list --all)
  fi
  for p in "${patterns[@]}"; do
    out=$(
      {
        git grep --untracked -nIiE -e "$p" || true
        ((${#revs[@]} == 0)) || printf '%s\n' "${revs[@]}" | xargs -r git grep -nIiE -e "$p" || true
      } | while IFS= read -r line; do
        sed -E "s/$allow//g" <<<"$line" | grep -qiE -e "$p" && printf '%s\n' "$line"
      done || true
    )
    if [[ -n $out ]]; then
      printf '%s\n' "$out"
      hits=1
    fi
  done

  # Binary files can't be grepped; list them so a person looks at them.
  local all text binary
  all=$(git ls-files --cached --others --exclude-standard | sort -u)
  text=$(git grep --untracked -I -l -e '' | sort -u || true)
  binary=$(comm -23 <(printf '%s\n' "$all") <(printf '%s\n' "$text") |
    while IFS= read -r f; do [[ -s $f ]] && printf '%s\n' "$f"; done || true)
  if [[ -n $binary ]]; then
    printf 'binary file, not scanned: %s\n' "$binary"
    hits=1
  fi

  # Commit metadata: every author and committer email should be a noreply one.
  if ((${#revs[@]})); then
    out=$(git log --all --format='%ae%n%ce' | sort -u | grep -vxE "$allow" || true)
    if [[ -n $out ]]; then
      printf 'commit email: %s\n' "$out"
      hits=1
    fi
  fi

  if ((hits)); then
    echo "scan: review the lines above" >&2
    return 1
  fi
  echo "scan: no matches in the working tree, ${#revs[@]} commit(s) or commit emails (denylist: $([[ -f $denylist ]] && echo used || echo none))"
}

if [[ ${1:-} == --scan-repo ]]; then
  scan_repo
  exit
fi

out=$("$REPO/bootstrap.sh" --dry-run --yes --bar --theme --webapps "$@" 2>&1)
drift=$(grep -E '^   (would|WARN) ' <<<"$out" || true)
if [[ -z $drift ]]; then
  echo "no drift: this machine matches the repo"
else
  printf '%s\n' "$drift"
  echo "drift: $(grep -c . <<<"$drift") item(s); run ./bootstrap.sh to apply, or update the repo"
fi
