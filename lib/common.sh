# shellcheck shell=bash
# Helpers shared by bootstrap.sh and scripts/drift.sh. Source, don't execute.
#
# Callers set DRY_RUN=1 to turn every change into a "would ..." line, and may
# set LOG_FILE to append a copy of the output there (never in dry-run).

DRY_RUN=${DRY_RUN:-0}
LOG_FILE=${LOG_FILE:-}
BACKUP_DIR=${BACKUP_DIR:-$HOME/.local/share/omarchy-setup-backups}
STAMP=${STAMP:-$(date +%Y%m%d-%H%M%S)}

# Counters for the end-of-run summary.
N_OK=0 N_CHANGED=0 N_WARN=0

_log() {
  [[ -n $LOG_FILE && $DRY_RUN == 0 ]] || return 0
  printf '%s %s\n' "$(date '+%F %T')" "$*" >>"$LOG_FILE"
}

step() { printf '\n== %s\n' "$*"; _log "== $*"; }
say()  { printf '   %s\n' "$*"; _log "   $*"; }
ok()   { printf '   ok      %s\n' "$*"; _log "ok $*"; N_OK=$((N_OK + 1)); }
warn() { printf '   WARN    %s\n' "$*" >&2; _log "WARN $*"; N_WARN=$((N_WARN + 1)); }
die()  { printf 'error: %s\n' "$*" >&2; _log "ERROR $*"; exit 1; }

# Print a command as a shell-quoted string.
_quote() { local out; printf -v out '%q ' "$@"; printf '%s' "${out% }"; }

# Run a command that changes the machine, or describe it in dry-run.
run() {
  N_CHANGED=$((N_CHANGED + 1))
  if [[ $DRY_RUN == 1 ]]; then
    printf '   would   %s\n' "$(_quote "$@")"
    return 0
  fi
  printf '   run     %s\n' "$(_quote "$@")"
  _log "run $(_quote "$@")"
  "$@"
}

# Copy a file (following symlinks, so a linked file's content is saved) into
# BACKUP_DIR. Prints the backup path on stdout.
backup() {
  local src=$1 name dest
  [[ -e $src ]] || return 0
  name=${src#"$HOME"/}
  name=${name//\//_}
  name=${name#.}
  dest="$BACKUP_DIR/$name.$STAMP"
  if [[ $DRY_RUN == 1 ]]; then
    printf '   would   back up %s -> %s\n' "$src" "$dest" >&2
  else
    mkdir -p "$BACKUP_DIR"
    cp -L -- "$src" "$dest"
    _log "backup $src -> $dest"
  fi
  printf '%s\n' "$dest"
}

# Make dest a symlink to src. Backs up whatever was there unless it was
# already a symlink into this repo.
link() {
  local src=$1 dest=$2
  if [[ -L $dest && $(readlink -- "$dest") == "$src" ]]; then
    ok "link $dest"
    return 0
  fi
  if [[ -e $dest || -L $dest ]]; then
    if [[ ! -L $dest || $(readlink -- "$dest") != "$REPO"/* ]]; then
      backup "$dest" >/dev/null
    fi
  fi
  [[ -d $(dirname -- "$dest") ]] || run mkdir -p "$(dirname -- "$dest")"
  run ln -sfn -- "$src" "$dest"
}

# Append a line to a file unless the exact line is already there.
ensure_line() {
  local file=$1 line=$2
  if [[ -f $file ]] && grep -qxF -- "$line" "$file"; then
    ok "$file has: $line"
    return 0
  fi
  [[ -f $file ]] && backup "$file" >/dev/null
  if [[ $DRY_RUN == 1 ]]; then
    printf '   would   append to %s: %s\n' "$file" "$line"
    N_CHANGED=$((N_CHANGED + 1))
  else
    mkdir -p "$(dirname -- "$file")"
    printf '%s\n' "$line" >>"$file"
    say "appended to $file: $line"
    N_CHANGED=$((N_CHANGED + 1))
  fi
}

# True if the package is installed. Reads pacman's local database directly so
# checks (and dry runs) never invoke pacman. Directory names are
# <name>-<pkgver>-<pkgrel>, so strip the last two dash fields and compare.
pkg_present() {
  local pkg=$1 dir base
  for dir in /var/lib/pacman/local/"$pkg"-*/; do
    [[ -d $dir ]] || continue
    base=${dir%/}
    base=${base##*/}
    base=${base%-*}
    base=${base%-*}
    [[ $base == "$pkg" ]] && return 0
  done
  return 1
}

# Print the non-comment, non-blank lines of a list file, trimmed.
list_lines() {
  [[ -f $1 ]] || return 0
  sed -e 's/#.*//' -e 's/^[[:space:]]*//' -e 's/[[:space:]]*$//' -e '/^$/d' -- "$1"
}

# Find the running Hyprland instance. Returns 1 when
# there is no usable session, or when HOME is not the login home (a test HOME
# must never reload or retheme the real desktop).
have_session() {
  local login_home sig
  login_home=$(getent passwd "$(id -un)" | cut -d: -f6)
  [[ $HOME == "$login_home" ]] || return 1
  if [[ -z ${HYPRLAND_INSTANCE_SIGNATURE:-} ]]; then
    # shellcheck disable=SC2012  # names are hex signatures; ls -t is the point
    sig=$(ls -t "${XDG_RUNTIME_DIR:-/run/user/$(id -u)}/hypr" 2>/dev/null | head -1 || true)
    [[ -n $sig ]] && export HYPRLAND_INSTANCE_SIGNATURE=$sig
  fi
  [[ -n ${HYPRLAND_INSTANCE_SIGNATURE:-} ]] && command -v hyprctl >/dev/null
}
