#!/usr/bin/env bash
# Apply mbito's Omarchy setup (bindings, bar, theme, packages) to this machine.
# Idempotent: each step checks state first and only acts on differences.
# Everything goes through Omarchy's own commands. Run ./bootstrap.sh --help.
set -euo pipefail

REPO=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd -P)
# shellcheck source=lib/common.sh
source "$REPO/lib/common.sh"

STATE_DIR="$HOME/.local/state/omarchy-setup"
PROFILE_FILE="$HOME/.config/omarchy-setup/profile"
HYPR="$HOME/.config/hypr"
STUB_REQUIRE='require("hypr.mbito.bindings")'
STUB_MARKER='-- ---- local additions below ----'
INPUT_REQUIRE='require("hypr.mbito.input") -- omarchy-setup'
DEFAULT_PROFILE=lite

ALL_STEPS="packages hypr font theme bar screensaver webapps browser voxtype services verify"
PROFILE="" EXTRA_GROUPS="" ONLY="" SKIP="" WANT_BAR=0 WANT_THEME=0 WANT_WEBAPPS=0 WANT_BROWSER=0 WANT_RADIO=0 ASSUME_YES=0
STUB_BACKUP="" NO_SESSION=0 DEFERRED=()

usage() {
  cat <<EOF
Usage: ./bootstrap.sh [options]

  --profile NAME     lite (default), laptop or desktop; remembered for next time
  --groups a,b       add package groups on top of the profile, e.g. --groups vpn
  --dry-run          print what would change; change nothing
  --webapps          create launcher entries for the bound web apps
  --browser          install Google Chrome and make it the default browser
  --radio            add the Radio Atlas bar plugin (streams internet radio;
                     re-applies the bar layout, after a backup)
  --only a,b         run only these steps
  --skip a,b         skip these steps
  --bar              overwrite the bar layout again (it is applied on the first run)
  --theme            apply the profile's theme again (it is applied on the first run)
  --yes              don't ask for confirmation
  -h, --help         this help

Profiles: $(profiles)
Groups:   $(groups)
Steps, in order: $ALL_STEPS
EOF
}

profiles() { find "$REPO/profiles" -mindepth 2 -maxdepth 2 -name profile.conf -printf '%h\n' | xargs -n1 basename | sort | tr '\n' ' '; }
groups() { find "$REPO/packages/groups" -name '*.txt' -printf '%f\n' | sed 's/\.txt$//' | sort | tr '\n' ' '; }

while (($#)); do
  case $1 in
  --profile) PROFILE=${2:?--profile needs a name}; shift ;;
  --profile=*) PROFILE=${1#*=} ;;
  --groups) EXTRA_GROUPS=${2:?--groups needs group names}; shift ;;
  --groups=*) EXTRA_GROUPS=${1#*=} ;;
  --dry-run) DRY_RUN=1 ;;
  --only) ONLY=${2:?--only needs steps}; shift ;;
  --skip) SKIP=${2:?--skip needs steps}; shift ;;
  --bar) WANT_BAR=1 ;;
  --theme) WANT_THEME=1 ;;
  --webapps) WANT_WEBAPPS=1 ;;
  --browser) WANT_BROWSER=1 ;;
  --radio) WANT_RADIO=1 WANT_BAR=1 ;;
  --yes | -y) ASSUME_YES=1 ;;
  -h | --help) usage; exit 0 ;;
  *) usage >&2; die "unknown option: $1" ;;
  esac
  shift
done

for s in ${ONLY//,/ } ${SKIP//,/ }; do
  [[ " $ALL_STEPS " == *" $s "* ]] || die "unknown step: $s"
done
for g in ${EXTRA_GROUPS//,/ }; do
  [[ -f $REPO/packages/groups/$g.txt ]] || die "unknown package group: $g (have: $(groups))"
done

want() {
  local s=$1
  [[ ",$SKIP," == *",$s,"* ]] && return 1
  [[ -n $ONLY ]] && { [[ ",$ONLY," == *",$s,"* ]]; return; }
  case $s in
  webapps) ((WANT_WEBAPPS)) ;;
  browser) ((WANT_BROWSER)) ;;
  services) [[ " $PKG_GROUPS " == *" vpn "* ]] ;;
  *) return 0 ;;
  esac
}

first_run() { [[ ! -f $STATE_DIR/first-run-done ]]; }

# ---------------------------------------------------------------- 0 preflight

# --profile wins, then the profile saved by an earlier run, then lite.
# There is no hardware or hostname guessing.
resolve_profile() {
  if [[ -z $PROFILE && -f $PROFILE_FILE ]]; then
    PROFILE=$(<"$PROFILE_FILE")
    say "profile from $PROFILE_FILE: $PROFILE"
  fi
  if [[ -z $PROFILE ]]; then
    PROFILE=$DEFAULT_PROFILE
    say "no --profile given; using $PROFILE (the minimal one)"
  fi
  [[ $PROFILE =~ ^[a-z0-9-]+$ && -f $REPO/profiles/$PROFILE/profile.conf ]] ||
    die "unknown profile '$PROFILE' (have: $(profiles))"
  PDIR="$REPO/profiles/$PROFILE"
}

load_profile() {
  PKG_GROUPS="" THEME="" BG="" FONT="" TERM_FONT_SIZE=""
  # shellcheck source=profiles/lite/profile.conf
  source "$PDIR/profile.conf"
  local g
  for g in ${EXTRA_GROUPS//,/ }; do
    [[ " $PKG_GROUPS " == *" $g "* ]] || PKG_GROUPS="${PKG_GROUPS:+$PKG_GROUPS }$g"
  done
}

# The profile's copy of a file, if it has one.
profile_file() { [[ -e $PDIR/$1 ]] && printf '%s\n' "$PDIR/$1"; }

preflight() {
  step "preflight"
  ((EUID != 0)) || die "run as your user, not root (Omarchy's installers ask for sudo themselves)"
  command -v omarchy >/dev/null || die "omarchy is not on PATH; is this an Omarchy machine? See https://omarchy.org"
  command -v jq >/dev/null || die "jq is missing"
  export OMARCHY_PATH=${OMARCHY_PATH:-/usr/share/omarchy}

  resolve_profile
  load_profile
  say "profile $PROFILE, package groups: ${PKG_GROUPS:-none}"
  ((DRY_RUN == 0)) || say "dry run: nothing will be changed"

  if ((!DRY_RUN && !ASSUME_YES)); then
    [[ -t 0 ]] || die "not a terminal; pass --yes to run unattended, or --dry-run"
    local answer
    read -rp "   Apply profile '$PROFILE' to this machine? [y/N] " answer
    [[ $answer == [yY]* ]] || die "cancelled"
  fi

  if ((!DRY_RUN)); then
    mkdir -p "$STATE_DIR" "$(dirname "$PROFILE_FILE")"
    LOG_FILE="$STATE_DIR/bootstrap.log"
    _log "start profile=$PROFILE groups=$PKG_GROUPS"
    [[ -f $PROFILE_FILE && $(<"$PROFILE_FILE") == "$PROFILE" ]] || printf '%s\n' "$PROFILE" >"$PROFILE_FILE"
  fi

  # A list of what was installed before the first run, so packages can be undone.
  if compgen -G "$STATE_DIR/baseline-*.txt" >/dev/null; then
    ok "package baseline saved earlier"
  elif ((DRY_RUN)); then
    say "would save the installed package list to $STATE_DIR/baseline-$(date +%F).txt"
  else
    pacman -Qqe >"$STATE_DIR/baseline-$(date +%F).txt"
    say "saved package baseline to $STATE_DIR/baseline-$(date +%F).txt"
  fi
}

# ----------------------------------------------------------------- 1 packages

step_packages() {
  step "packages"
  local files=("$REPO/packages/base.txt") g line pkg args f
  for g in $PKG_GROUPS; do
    [[ -f $REPO/packages/groups/$g.txt ]] || die "profile $PROFILE names unknown package group '$g'"
    files+=("$REPO/packages/groups/$g.txt")
  done
  f=$(profile_file packages.txt) && files+=("$f")

  local repo_missing=() aur_missing=() installers=() present=0 flag
  while IFS= read -r line; do
    case $line in
    @*)
      IFS='|' read -r args pkg flag <<<"${line#@}"
      if pkg_present "$pkg"; then
        present=$((present + 1))
      elif [[ $flag == reboot ]]; then
        DEFERRED+=("$args") # it ends by offering a reboot, so it runs last
      else
        installers+=("$args")
      fi ;;
    aur:*)
      pkg=${line#aur:}
      if pkg_present "$pkg"; then present=$((present + 1)); else aur_missing+=("$pkg"); fi ;;
    *)
      if pkg_present "$line"; then present=$((present + 1)); else repo_missing+=("$line"); fi ;;
    esac
  done < <(for f in "${files[@]}"; do list_lines "$f"; done | awk '!seen[$0]++')

  ok "$present packages already installed"
  local failed=()
  for args in "${installers[@]}"; do
    # shellcheck disable=SC2086  # args is a word list like "install editor vscode"
    run omarchy $args || failed+=("$args")
  done
  if ((${#repo_missing[@]})); then
    run omarchy pkg add "${repo_missing[@]}" || failed+=("${repo_missing[@]}")
  fi
  if ((${#aur_missing[@]})); then
    if ((!DRY_RUN)) && ! omarchy pkg aur accessible >/dev/null 2>&1; then
      warn "the AUR is not reachable; skipping: ${aur_missing[*]}"
    else
      run omarchy pkg aur add "${aur_missing[@]}" || failed+=("${aur_missing[@]}")
    fi
  fi
  ((${#failed[@]} == 0)) || warn "did not install: ${failed[*]} (re-run to retry)"
  for args in "${DEFERRED[@]}"; do
    say "deferred to the end of the run (it offers a reboot): omarchy $args"
  done
}

# Installers that finish by offering a reboot (none of them has a flag to
# skip it) run after everything else, so accepting the reboot loses nothing.
run_deferred() {
  ((${#DEFERRED[@]})) || return 0
  step "installers that offer a reboot"
  say "a reboot (or at least a log out and back in) is needed when these finish; accepting the offer is safe, everything else is done"
  local args
  for args in "${DEFERRED[@]}"; do
    # shellcheck disable=SC2086  # args is a word list like "install gaming steam"
    run omarchy $args || warn "omarchy $args failed (re-run to retry)"
  done
}

# --------------------------------------------------------------------- 2 hypr

# Remove symlinks in dir that point into the repo but aren't in the wanted list.
prune_repo_links() {
  local dir=$1; shift
  local l
  for l in "$dir"/*.lua; do
    [[ -L $l ]] || continue
    [[ $(readlink -- "$l") == "$REPO"/* ]] || continue
    [[ " $* " == *" ${l##*/} "* ]] && continue
    run rm -f -- "$l"
  done
}

# Print the blocks of an old bindings.lua to keep below the stub marker:
# everything after the marker if there is one, otherwise Omarchy's dictation
# migration block (machines that had the old dictation keys).
local_blocks() {
  local file=$1
  if grep -qxF -- "$STUB_MARKER" "$file"; then
    awk -v m="$STUB_MARKER" 'found { print } $0 == m { found = 1 }' "$file"
    return
  fi
  awk '
    /^-- Dictation keys from before/ { inblk = 1 }
    inblk { print; if ($0 ~ /^end[[:space:]]*$/) { inblk = 0; print "" } }
  ' "$file"
}

# Warn about code lines in the old file that are neither carried over nor in
# the repo (comparison ignores case and spaces). They stay in the backup.
report_dropped() {
  local old=$1 kept=$2 norm known
  norm() { tr -d '[:space:]' | tr '[:upper:]' '[:lower:]'; }
  known=$(cat "$REPO"/config/hypr/mbito/*.lua "$REPO"/profiles/*/hypr/*.lua <(printf '%s\n' "$kept") |
    while IFS= read -r l; do printf '%s\n' "$l" | norm; echo; done)
  while IFS= read -r l; do
    [[ $l =~ ^[[:space:]]*(--|$) ]] && continue
    grep -qxF -- "$(printf '%s' "$l" | norm)" <<<"$known" ||
      warn "not carried over from your old bindings.lua (it is in the backup; to keep it, add it below the marker): $l"
  done <"$old"
}

write_stub() {
  local b=$HYPR/bindings.lua kept="" tmp
  if [[ -f $b && ! -L $b ]] && grep -qxF -- "$STUB_REQUIRE" "$b" && grep -qxF -- "$STUB_MARKER" "$b"; then
    ok "$b is the stub"
    return
  fi
  if [[ -e $b ]]; then
    kept=$(local_blocks "$b")
    report_dropped "$b" "$kept"
    STUB_BACKUP=$(backup "$b")
    [[ -L $b ]] && say "$b is a symlink to $(readlink -- "$b"); replacing the link (its target is not modified)"
  fi
  N_CHANGED=$((N_CHANGED + 1))
  if ((DRY_RUN)); then
    say "would write the stub to $b, keeping $(grep -c . <<<"$kept" || true) local lines"
    return
  fi
  tmp=$(mktemp "$HYPR/.bindings.lua.XXXXXX")
  {
    echo '-- Bindings from omarchy-setup live in ~/.config/hypr/mbito/ (linked to the repo).'
    echo '-- Add your own bindings below the marker; they load last, so they win.'
    echo "$STUB_REQUIRE"
    echo "$STUB_MARKER"
    [[ -n $kept ]] && printf '%s\n' "$kept"
  } >"$tmp"
  chmod 0644 "$tmp"
  mv -f -- "$tmp" "$b" # mv replaces a symlink itself, never its target
  say "wrote the stub to $b"
}

step_hypr() {
  step "hypr"
  local f names=()
  [[ ! -L $HYPR/mbito ]] || die "$HYPR/mbito is a symlink; move it away and re-run"
  [[ -d $HYPR/mbito ]] || run mkdir -p "$HYPR/mbito"
  for f in "$REPO"/config/hypr/mbito/*.lua; do
    names+=("${f##*/}")
    link "$f" "$HYPR/mbito/${f##*/}"
  done
  prune_repo_links "$HYPR/mbito" "${names[@]}"

  names=()
  for f in "$PDIR"/hypr/*.lua; do
    [[ -e $f ]] || continue
    names+=("${f##*/}")
    link "$f" "$HYPR/mbito/host/${f##*/}"
  done
  [[ -d $HYPR/mbito/host ]] && prune_repo_links "$HYPR/mbito/host" "${names[@]}"
  ((${#names[@]})) || ok "profile $PROFILE has no profile-only hypr files"

  write_stub
  ensure_line "$HYPR/input.lua" "$INPUT_REQUIRE"
  if profile_file hypr/monitors.lua >/dev/null; then
    ensure_line "$HYPR/monitors.lua" 'require("hypr.mbito.load")("monitors") -- omarchy-setup'
  fi
}

# --------------------------------------------------------------------- 3 font

# set_size file regex replacement: rewrite only the matching size line.
set_size() {
  local file=$1 match=$2 want=$3 cur
  [[ -f $file ]] || return 0
  cur=$(grep -E -m1 -- "$match" "$file" || true)
  if [[ -z $cur ]]; then
    warn "no font size line in $file"
  elif [[ $cur == "$want" ]]; then
    ok "${file#"$HOME"/}: $want"
  else
    backup "$file" >/dev/null
    run sed -i -E "s|$match|$want|" "$file"
  fi
}

step_font() {
  step "font"
  if have_session; then
    local cur
    cur=$(omarchy font current)
    if [[ $cur == "$FONT" ]]; then ok "font $FONT"; else run omarchy font set "$FONT" || warn "font set failed"; fi
  else
    warn "no Hyprland session for this HOME; skipping font set (run from a desktop terminal)"; NO_SESSION=1
  fi
  local s=$TERM_FONT_SIZE
  [[ -n $s ]] || return 0
  set_size "$HOME/.config/alacritty/alacritty.toml" '^size = [0-9.]+$' "size = $s"
  set_size "$HOME/.config/ghostty/config" '^font-size = [0-9.]+$' "font-size = $s"
  # kitty writes 8.0; compare the number so 8 and 8.0 are the same.
  if [[ -f $HOME/.config/kitty/kitty.conf ]]; then
    local k
    k=$(sed -n -E 's/^font_size[[:space:]]+([0-9.]+).*/\1/p' "$HOME/.config/kitty/kitty.conf" | head -1)
    if [[ -n $k ]] && awk -v a="$k" -v b="$s" 'BEGIN { exit !(a + 0 == b + 0) }'; then
      ok ".config/kitty/kitty.conf: font_size $k"
    else
      set_size "$HOME/.config/kitty/kitty.conf" '^font_size[[:space:]]+[0-9.]+$' "font_size $s.0"
    fi
  fi
  if [[ -f $HOME/.config/foot/foot.ini ]]; then
    local line
    line=$(grep -m1 '^font=' "$HOME/.config/foot/foot.ini" || true)
    if [[ $line == *":size=$s" || $line == *":size=$s,"* ]]; then
      ok ".config/foot/foot.ini: size=$s"
    elif [[ -n $line ]]; then
      backup "$HOME/.config/foot/foot.ini" >/dev/null
      run sed -i -E "/^font=/s/:size=[0-9.]+/:size=$s/" "$HOME/.config/foot/foot.ini"
    fi
  fi
}

# -------------------------------------------------------------------- 4 theme

theme_dir() {
  local d
  for d in "$HOME/.config/omarchy/themes/$1" "$OMARCHY_PATH/themes/$1"; do
    [[ -d $d ]] && { echo "$d"; return 0; }
  done
  return 1
}

step_theme() {
  step "theme"
  local d cur cur_bg dir
  # A fork can ship its own theme as profiles/<profile>/theme/<name>/.
  for d in "$PDIR"/theme/*/; do
    [[ -d $d ]] || continue
    d=${d%/}
    link "$d" "$HOME/.config/omarchy/themes/${d##*/}"
  done
  cur=$(cat "$HOME/.local/state/omarchy/current/theme.name" 2>/dev/null || echo unknown)
  cur_bg=$(basename -- "$(readlink -f "$HOME/.local/state/omarchy/current/background" 2>/dev/null || echo none)")
  if [[ $cur == "$THEME" && ( -z $BG || $cur_bg == "$BG" ) ]]; then
    ok "theme $THEME${BG:+, background $BG}"
    return
  fi
  if ! first_run && ((!WANT_THEME)); then
    warn "theme is $cur/$cur_bg, profile wants $THEME/${BG:-any}; pass --theme to apply"
    return
  fi
  dir=$(theme_dir "$THEME") || { warn "theme '$THEME' is not installed; skipping"; return; }
  have_session || { warn "no Hyprland session for this HOME; skipping theme (run from a desktop terminal)"; NO_SESSION=1; return; }
  [[ $cur == "$THEME" ]] || run omarchy theme set "$THEME" || warn "theme set failed"
  if [[ -n $BG ]]; then
    if [[ -f $dir/backgrounds/$BG ]]; then
      run omarchy theme bg set "$dir/backgrounds/$BG" || warn "background set failed"
    else
      warn "background $BG not found in $dir/backgrounds"
    fi
  fi
}

# ---------------------------------------------------------------------- 5 bar

# Install a third-party bar plugin at a pinned commit. `omarchy plugin add`
# only takes a URL and clones its default branch, so clone and check out the
# pin first, then add from that local clone (Omarchy validates it as usual),
# and point the plugin's origin back at upstream for `omarchy plugin update`.
add_pinned_plugin() {
  local id=$1 url=$2 commit=$3 dir="$HOME/.config/omarchy/plugins/$1" head tmp
  if [[ -d $dir ]]; then
    head=$(git -C "$dir" rev-parse HEAD 2>/dev/null || echo unknown)
    if [[ $head == "$commit" ]]; then
      ok "plugin $id at ${commit:0:12}"
    else
      warn "plugin $id is at ${head:0:12}, this repo pins ${commit:0:12}; left as is"
    fi
    return
  fi
  N_CHANGED=$((N_CHANGED + 1))
  if ((DRY_RUN)); then
    printf '   would   add plugin %s from %s at commit %s\n' "$id" "$url" "${commit:0:12}"
    return
  fi
  say "adding plugin $id from $url at ${commit:0:12}"
  tmp=$(mktemp -d)
  if git clone --quiet -- "$url" "$tmp/$id" &&
    git -C "$tmp/$id" checkout --quiet -B pinned "$commit" &&
    [[ $(git -C "$tmp/$id" rev-parse HEAD) == "$commit" ]] &&
    omarchy plugin add "$tmp/$id" --yes &&
    git -C "$dir" remote set-url origin "$url"; then
    _log "plugin $id $url $commit"
  else
    warn "plugin $id failed to install"
  fi
  rm -rf -- "$tmp"
}

step_bar() {
  step "bar"
  local src dest="$HOME/.config/omarchy/shell.json" want id url commit extra patch pid pdir
  local radio="$REPO/config/omarchy/plugins-radio.txt" radio_ids='[]'
  src=$(profile_file omarchy/shell.json) || src="$REPO/config/omarchy/shell.json"
  # Opt-in network plugins (--radio) go in the centre-right of the bar, before
  # the update indicator.
  if ((WANT_RADIO)); then
    radio_ids=$(list_lines "$radio" | awk '{ print $1 }' | jq -R . | jq -s .)
  fi
  # Keep the "plugins" entries already in the user's file (installers such as
  # voxtype's add their own there); everything else comes from the repo.
  want=$(jq -S --argjson add "$radio_ids" --slurpfile cur <(if [[ -f $dest ]] && jq -e . "$dest" >/dev/null 2>&1; then cat "$dest"; else echo '{}'; fi) '
    .plugins = ((.plugins + ($cur[0].plugins // [])) | unique_by(.id))
    | reduce $add[] as $id (.;
        .bar.layout.centerEnd |= ((. // []) as $ce
          | if any($ce[]; .id == $id) then $ce
            else ($ce | map(.id) | index("omarchy.system-update")) as $i
              | if $i then $ce[:$i] + [{id: $id}] + $ce[$i:] else $ce + [{id: $id}] end
            end))' "$src")
  if [[ -f $dest ]] && [[ $(jq -S . "$dest" 2>/dev/null) == "$want" ]]; then
    ok "bar layout matches ${src#"$REPO"/}"
  elif ! first_run && ((!WANT_BAR)); then
    warn "bar layout differs from ${src#"$REPO"/}; pass --bar to overwrite it"
  else
    backup "$dest" >/dev/null
    N_CHANGED=$((N_CHANGED + 1))
    if ((DRY_RUN)); then
      printf '   would   write the bar layout from %s to %s\n' "${src#"$REPO"/}" "$dest"
    else
      mkdir -p "$(dirname -- "$dest")"
      printf '%s\n' "$want" >"$dest"
      say "wrote the bar layout from ${src#"$REPO"/} to $dest"
    fi
  fi

  while read -r id url commit extra; do
    if [[ ! $commit =~ ^[0-9a-f]{40}$ || -n $extra ]]; then
      warn "plugin line for '$id' needs: <id> <url> <40-character commit>; skipping it"
      continue
    fi
    add_pinned_plugin "$id" "$url" "$commit"
  done < <(list_lines "$REPO/config/omarchy/plugins.txt"; list_lines "$PDIR/omarchy/plugins.txt"
    if ((WANT_RADIO)); then list_lines "$radio"; fi)

  # Cloned built-in plugins: config/omarchy/clones.txt lists "<source-id> <clone-id>".
  # The clone is the editable copy a patch below applies to.
  local csrc cid
  while read -r csrc cid _; do
    [[ -n $cid ]] || continue
    if [[ -d $HOME/.config/omarchy/plugins/$cid ]]; then ok "plugin $cid"; else run omarchy plugin clone "$csrc" || warn "plugin $cid failed to clone"; fi
  done < <(list_lines "$REPO/config/omarchy/clones.txt")

  # Local plugin patches: config/omarchy/patches/<plugin-id>.patch, applied with
  # git apply. Re-run after `omarchy plugin update` resets a plugin.
  for patch in "$REPO"/config/omarchy/patches/*.patch; do
    [[ -e $patch ]] || continue
    pid=$(basename "$patch" .patch); pdir=$HOME/.config/omarchy/plugins/$pid
    if [[ ! -d $pdir ]]; then
      if ((DRY_RUN)); then say "would patch plugin $pid after it is installed"; else warn "plugin $pid missing; patch skipped"; fi
    elif git -C "$pdir" apply --reverse --check "$patch" 2>/dev/null; then
      ok "plugin patch $pid"
    elif git -C "$pdir" apply --check "$patch" 2>/dev/null; then
      run git -C "$pdir" apply "$patch"
      if have_session; then run omarchy restart shell; fi
    else
      warn "plugin patch $pid no longer applies (plugin changed upstream); see config/omarchy/patches/README.md"
    fi
  done
}

# -------------------------------------------------------------- 6 screensaver

step_screensaver() {
  step "screensaver"
  local src dest="$HOME/.config/omarchy/branding/screensaver.txt"
  src=$(profile_file omarchy/screensaver.txt) || src="$REPO/config/omarchy/screensaver.txt"
  if cmp -s "$src" "$dest"; then
    ok "screensaver matches"
  else
    backup "$dest" >/dev/null
    run install -D -m 0644 "$src" "$dest"
  fi
}

# ------------------------------------------------------------------ 7 webapps

webapp_installed() {
  local name=$1 url=$2 apps="$HOME/.local/share/applications"
  [[ -f $apps/$name.desktop ]] && return 0
  compgen -G "$apps/*.desktop" >/dev/null || return 1
  grep -qsxF -e "Exec=omarchy-launch-webapp $url" -e "Exec=omarchy-launch-webapp \"$url\"" "$apps"/*.desktop
}

step_webapps() {
  step "webapps"
  local name url icon
  while IFS=$'\t' read -r name url icon; do
    [[ -z $name || $name == \#* ]] && continue
    [[ $icon == "-" ]] && icon=""
    if webapp_installed "$name" "$url"; then
      ok "web app $name"
    else
      run omarchy webapp install "$name" "$url" "$icon" || warn "web app $name failed"
    fi
  done <"$REPO/config/webapps.tsv"
}

# ------------------------------------------------------------------ 8 browser

# Opt-in (--browser): Google Chrome as the default browser.
step_browser() {
  step "browser"
  if pkg_present google-chrome; then
    ok "google-chrome installed"
  else
    run omarchy install browser chrome || { warn "Chrome install failed"; return; }
  fi
  # Omarchy's chrome-flags.conf force-loads its bundled extensions with
  # --load-extension. Sites behind Akamai bot protection then answer
  # "Access Denied", even in incognito. Keep the other flags, drop that line.
  local flags=$HOME/.config/chrome-flags.conf
  if [[ -f $flags ]] && grep -q '^--load-extension' "$flags"; then
    backup "$flags" >/dev/null
    run sed -i '/^--load-extension/d' "$flags"
    say "removed --load-extension from chrome-flags.conf; restart Chrome to apply"
  else
    ok "chrome-flags.conf has no --load-extension"
  fi

  have_session || { warn "no Hyprland session for this HOME; skipping default browser"; return; }
  if [[ $(omarchy default browser 2>/dev/null) == chrome ]]; then
    ok "default browser chrome"
  else
    run omarchy default browser chrome || warn "could not set the default browser"
  fi
}

# ------------------------------------------------------------------ voxtype

# Merge the profile's voxtype snippet into the live config key by key. Assumes
# each key name is unique in the file, which holds for the keys we set.
step_voxtype() {
  step "voxtype"
  local src dest="$HOME/.config/voxtype/config.toml"
  local section="" line key cur
  src=$(profile_file voxtype/config.toml) || { ok "profile $PROFILE uses the voxtype defaults"; return; }
  [[ -f $dest ]] || { warn "$dest does not exist yet (the dictation installer creates it); re-run after it"; return; }
  local backed_up=0
  while IFS= read -r line; do
    if [[ $line =~ ^\[(.+)\]$ ]]; then section=${BASH_REMATCH[1]}; continue; fi
    key=${line%%=*}; key=${key%% }
    cur=$(grep -E -m1 "^$key[[:space:]]*=" "$dest" || true)
    if [[ $cur == "$line" ]]; then
      ok "voxtype $key"
      continue
    fi
    ((backed_up)) || { backup "$dest" >/dev/null; backed_up=1; }
    if [[ -n $cur ]]; then
      run sed -i -E "s|^$key[[:space:]]*=.*|$line|" "$dest"
    elif grep -qxF "[$section]" "$dest"; then
      run sed -i "/^\[$section\]\$/a $line" "$dest"
    else
      run sh -c 'printf "\n[%s]\n%s\n" "$1" "$2" >>"$3"' _ "$section" "$line" "$dest"
    fi
  done < <(list_lines "$src")
}

# ----------------------------------------------------------------- 9 services

# Only with --groups vpn. Report only: it never logs in or connects.
step_services() {
  step "services (report only)"
  local u
  for u in nordvpnd tailscaled; do
    if [[ $(systemctl is-enabled "$u" 2>/dev/null) == enabled ]]; then ok "$u enabled"; else say "$u is not enabled yet (the packages step installs and enables it)"; fi
  done
  say "manual, once: sudo tailscale up, nordvpn login, then log out and back in (see docs/apps.md)"
}

# ------------------------------------------------------------------- 10 verify

step_verify() {
  step "verify"
  have_session || { warn "no Hyprland session for this HOME; skipping reload and checks"; return; }
  if ((DRY_RUN)); then
    say "would run hyprctl reload, then check hyprctl configerrors and the binding labels"
    return
  fi
  hyprctl reload >/dev/null
  sleep 1
  local errors
  errors=$(hyprctl configerrors 2>&1 | grep -v -x -e '' -e 'no errors' || true)
  if [[ -n $errors ]]; then
    warn "hyprctl configerrors:"
    printf '%s\n' "$errors" >&2
    if [[ -n $STUB_BACKUP && -f $STUB_BACKUP ]]; then
      cp -f -- "$STUB_BACKUP" "$HYPR/bindings.lua"
      hyprctl reload >/dev/null
      die "restored $HYPR/bindings.lua from $STUB_BACKUP; fix the Lua and re-run"
    fi
    die "Hyprland config has errors; fix them and re-run"
  fi
  ok "hyprctl configerrors is empty"
  local printed label missing=0
  printed=$(omarchy menu keybindings --print 2>/dev/null || true)
  while IFS= read -r label; do
    if grep -qF -- "$label" <<<"$printed"; then ok "binding '$label'"; else warn "binding '$label' is not registered"; missing=1; fi
  done < <(cat "$REPO/config/hypr/mbito/bindings.lua" "$(profile_file hypr/bindings.lua || echo /dev/null)" |
    sed -n -E 's/^o\.bind\("[^"]+", "([^"]+)".*/\1/p')
  ((missing == 0)) || warn "some bindings did not register; see omarchy menu keybindings --print"
}

# -------------------------------------------------------------------- main

preflight
for s in $ALL_STEPS; do
  want "$s" || continue
  "step_$s"
done

# The bar and theme apply on the first run only; if the theme couldn't apply
# (no desktop session), leave the next run as the "first run".
if ((!DRY_RUN && !NO_SESSION)); then
  touch "$STATE_DIR/first-run-done"
elif ((!DRY_RUN)); then
  say "the theme and font need a desktop session: re-run from a terminal on the desktop to finish"
fi
printf '\n== summary: %d ok, %d %s, %d warnings%s\n' "$N_OK" "$N_CHANGED" \
  "$( ((DRY_RUN)) && echo 'would change' || echo changed)" "$N_WARN" \
  "$( ((DRY_RUN)) || echo ", log $LOG_FILE, backups in $BACKUP_DIR")"
run_deferred
