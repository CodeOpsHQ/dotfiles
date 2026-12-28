#!/usr/bin/env bash

######################################################################
#        ______          __     ____                 __  ______      #
#       / ____/___  ____/ /__  / __ \____  _____    / / / / __ \     #
#      / /   / __ \/ __  / _ \/ / / / __ \/ ___/   / /_/ / / / /     #
#     / /___/ /_/ / /_/ /  __/ /_/ / /_/ (__  )   / __  / /_/ /      #
#     \____/\____/\__,_/\___/\____/ .___/____/   /_/ /_/\___\_\      #
#                                /_/                                 #
######################################################################

# CodeOps HQ dotfiles: one command, a full developer environment (Fedora and Ubuntu).
#
#   bash <(curl -fsSL https://raw.githubusercontent.com/CodeOpsHQ/dotfiles/main/bootstrap.sh)
#
# What it does, in order:
#   1. checks which tools your distro's packages can provide. If one is missing or too old, it shows
#      a list and asks before it installs anything from outside them (GitHub releases, other repos)
#   2. installs the tools: dnf (Fedora) or apt (Ubuntu), plus the ones you said yes to
#   3. clones this repo to ~/dotfiles (or updates it)
#   4. moves every config it's about to replace to   ~/.dotfiles-backup/<date>/   and links the new ones
#   5. asks which prompt you want: Powerlevel10k, Starship or Oh My Posh (all three look the same)
#   6. asks for your Git name and email (they're never stored in this repo)
#   7. installs the tmux and zsh plugins, makes zsh your shell
# Your configs aren't touched until every tool is installed. Safe to run again: it skips what's done.
#
# Options: --prompt powerlevel10k|starship|oh-my-posh   --name "Your Name"   --email you@example.com
#          --yes (no questions: use defaults, and yes to the tools from outside your distro's packages)
#          --no-gui (skip Ghostty and the Nerd Font)
set -euo pipefail
{ # one block, so bash reads the whole script before it runs any of it: a download that breaks halfway does nothing
USER=${USER:-$(id -un)}
# a stalled download (bad Wi-Fi, a slow mirror) gives up after 30 s instead of hanging forever
export GIT_HTTP_LOW_SPEED_LIMIT=1000 GIT_HTTP_LOW_SPEED_TIME=30

REPO_URL="${DOTFILES_REPO:-https://github.com/CodeOpsHQ/dotfiles.git}"
DOTFILES_DIR="${DOTFILES_DIR:-$HOME/dotfiles}"
OPT_DIR="$HOME/.local/opt"
STATE_DIR="${XDG_STATE_HOME:-$HOME/.local/state}/dotfiles"
BACKUP_DIR="$HOME/.dotfiles-backup/$(date +%Y-%m-%d_%H%M%S)"

# The dev-environment configs this script manages (paths relative to $HOME and to the repo).
# The desktop configs in the repo (sway, waybar, rofi…) are not touched.
LINKS=(
  .zshrc
  .p10k.zsh
  .config/zsh
  .config/starship
  .config/oh-my-posh
  .config/nvim
  .config/tmux/tmux.conf
  .config/tmux/layouts/app.window.sh
  .config/ghostty
  .config/kitty
  .config/lazygit
  .config/yazi
)

# Tools from GitHub, used only when your distro has no version that works, and only after you say yes.
# Fixed versions, tested with this config. The checksums are the ones GitHub shows on each release page.
NVIM_MIN=0.13      NVIM_VERSION=0.13.0
TMUX_MIN=3.8       TMUX_VERSION=3.8a
TS_MIN=0.26.1      TS_VERSION=0.27.3
GH_MIN=2.47
LAZYGIT_VERSION=0.69.0
case $(uname -m) in
  x86_64)
    NVIM_FILE=nvim-linux-x86_64.tar.gz
    NVIM_SHA=c5729f72f4e1928b5a986237f6b9e0751471724734389c3d6110dab857a805a0
    TMUX_FILE=tmux-$TMUX_VERSION-linux-x86_64.tar.gz
    TMUX_SHA=246a351ab97115f5ed73b76e34cf483e7fdfbee36ba0b1d2ccac6b3210b59c20
    TS_FILE=tree-sitter-cli-linux-x64.zip
    TS_SHA=89ec9033f64b5880b46a15b3cc00c4683ac08f649315b79c88c43a3c65a374d2
    LAZYGIT_FILE=lazygit_${LAZYGIT_VERSION}_linux_x86_64.tar.gz
    LAZYGIT_SHA=d4455e225c3bf0647175fec5469ba0bd0e356f165d6606c0ea7691d7d1f08108 ;;
  aarch64|arm64)
    NVIM_FILE=nvim-linux-arm64.tar.gz
    NVIM_SHA=2b7008f7f7dbf794b5d9e9a21422d629b4e46df98954b67eca1e0700c21f98b8
    TMUX_FILE=tmux-$TMUX_VERSION-linux-arm64.tar.gz
    TMUX_SHA=8ded7724c932105d36caa6a3ba841f9dd4f31ae825c4c5e1edce8fd9a30ecca2
    TS_FILE=tree-sitter-cli-linux-arm64.zip
    TS_SHA=9dae6d93f89b8b436dc117e87b5cc45fbbb425b2188c24b0e70df369eebecc3b
    LAZYGIT_FILE=lazygit_${LAZYGIT_VERSION}_linux_arm64.tar.gz
    LAZYGIT_SHA=ab0770a6fc15f30642f0840b7fa36c50f718b153c4c1d5f81516249b8b3f6f93 ;;
  *) NVIM_FILE="" TMUX_FILE="" TS_FILE="" LAZYGIT_FILE="" ;;
esac

PROMPT_CHOICE="" GIT_NAME="" GIT_EMAIL="" ASSUME_YES=0 GUI=auto
while (($#)); do
  case $1 in
    --prompt) PROMPT_CHOICE=$2; shift ;;
    --name)   GIT_NAME=$2; shift ;;
    --email)  GIT_EMAIL=$2; shift ;;
    --yes|-y) ASSUME_YES=1 ;;
    --no-gui) GUI=0 ;;
    -h|--help) sed -n '/^# CodeOps HQ/,/^#          --no-gui/s/^# \{0,1\}//p' "${BASH_SOURCE[0]}"; exit 0 ;;
    *) echo "unknown option: $1" >&2; exit 1 ;;
  esac
  shift
done

# ---------------------------------------------------------------- helpers
bold=$'\e[1m' green=$'\e[32m' yellow=$'\e[33m' red=$'\e[31m' reset=$'\e[0m'
step() { printf '\n%s==>%s %s%s%s\n' "$green" "$reset" "$bold" "$*" "$reset"; }
info() { printf '    %s\n' "$*"; }
warn() { printf '    %s!%s %s\n' "$yellow" "$reset" "$*"; }
die()  { printf '%sx%s %s\n' "$red" "$reset" "$*" >&2; exit 1; }
have() { command -v "$1" >/dev/null 2>&1; }
quiet() {  # run a command silently; show its output only if it fails. No stdin: a hidden question can't block it
  local log; log=$(mktemp)
  if "$@" >"$log" 2>&1 </dev/null; then rm -f "$log"; else local rc=$?; cat "$log" >&2; rm -f "$log"; return $rc; fi
}

# Questions read from the terminal, so this also works through `bash <(curl …)`.
ask() {  # ask "Question" default -> REPLY
  local q=$1 def=${2-}
  if ((ASSUME_YES)) || [[ ! -r /dev/tty ]]; then REPLY=$def; return; fi
  read -r -p "    $q${def:+ [$def]}: " REPLY </dev/tty || true
  REPLY=${REPLY:-$def}
}

has_tty() { { : </dev/tty; } 2>/dev/null; }
clean_version() { sed -E 's/^[0-9]+://; s/[^0-9.].*$//' <<<"$1"; }   # 1:0.9.5-6ubuntu2 -> 0.9.5
ver_ge() { [[ -n $1 && $(printf '%s\n%s\n' "$2" "$1" | sort -V | head -n1) == "$2" ]]; }
installed_version() {  # the version you have now ("" if it isn't installed)
  local out=""
  case $1 in
    nvim|tree-sitter|gh) have "$1" && out=$("$1" --version 2>/dev/null || true) ;;
    tmux) have tmux && out=$(tmux -V 2>/dev/null || true) ;;
  esac
  grep -oE '[0-9]+(\.[0-9]+)+' <<<"$out" | head -n1 || true
}
packaged_version() {  # the version your distro's packages offer ("" if there is none)
  local v
  if [[ $DISTRO == fedora ]]; then
    v=$(dnf -q repoquery --latest-limit 1 --qf '%{version}\n' "$1" 2>/dev/null | sort -V | tail -n1 || true)
  else
    v=$(LC_ALL=C apt-cache policy "$1" 2>/dev/null | awk '/Candidate:/ {print $2}' || true)
    [[ $v == "(none)" ]] && v=""
  fi
  clean_version "$v"
}

if ((EUID == 0)); then SUDO=""; else
  have sudo || die "sudo is needed to install packages"
  SUDO="sudo"
fi

# sudo drops environment variables, so tell apt here not to ask questions (time zone, services…)
APT=(env DEBIAN_FRONTEND=noninteractive apt-get)
[[ -n $SUDO ]] && APT=("$SUDO" "${APT[@]}")

[[ -r /etc/os-release ]] || die "can't detect the distro (/etc/os-release missing)"
. /etc/os-release
case " ${ID:-} ${ID_LIKE:-} " in
  *" fedora "*) DISTRO=fedora ;;
  *" ubuntu "*|*" debian "*) DISTRO=ubuntu ;;
  *) die "only Fedora and Ubuntu are supported (found: ${PRETTY_NAME:-unknown})" ;;
esac

if [[ $GUI == auto ]]; then
  [[ -n ${WAYLAND_DISPLAY:-}${DISPLAY:-} ]] && GUI=1 || GUI=0
fi

printf '%sCodeOps HQ dotfiles%s · %s\n' "$bold" "$reset" "${NAME:-$DISTRO}${VERSION_ID:+ $VERSION_ID}"

here=$(cd "$(dirname "${BASH_SOURCE[0]}")" 2>/dev/null && pwd || true)
if [[ -n $here && -f $here/bootstrap.sh && -d $here/.git ]]; then DOTFILES_DIR=$here; else here=""; fi

# You may have a ~/dotfiles of your own. Only a copy of this repo is used; anything else is never touched
address() { sed -E 's#^(https?://|ssh://)?([^@/]*@)?##; s#^([^/:]+):#\1/#; s#(\.git)?/*$##' <<<"${1,,}"; }   # https or ssh: the same
if [[ -z $here && -n $(ls -A "$DOTFILES_DIR" 2>/dev/null) ]]; then
  origin=$(sed -n '/^\[remote "origin"\]/,/^\[/s/^[[:space:]]*url = //p' "$DOTFILES_DIR/.git/config" 2>/dev/null | head -n 1 || true)
  if [[ $(address "$origin") != "$(address "$REPO_URL")" ]]; then
    info "There is already a $DOTFILES_DIR, and it isn't a copy of $(address "$REPO_URL")."
    info "Rename it, or use another folder: put DOTFILES_DIR=~/codeopshq-dotfiles in front of the command."
    die "stopped, nothing was changed"
  fi
fi

# ---------------------------------------------------------------- 1. what's outside the packages?
step "Checking what ${NAME:-$DISTRO}'s packages offer"
mkdir -p "$HOME/.local/bin"
export PATH="$HOME/.local/bin:$PATH"
if [[ $DISTRO == ubuntu ]]; then
  quiet "${APT[@]}" update || die "apt-get update failed (nothing was changed; check your connection and run this again)"
fi

# One entry per tool that the packages can't provide: key|name|they have|needed|where it comes from
OUTSIDE=()
declare -A USE=()       # USE[key]=package | have | outside | skip
declare -A NAMES=()
check_tool() {  # check_tool key name command package minimum source
  local key=$1 name=$2 cmd=$3 pkg=$4 min=$5 source=$6 v
  NAMES[$key]=$name
  if [[ -z $min ]]; then
    if have "$cmd"; then USE[$key]=have; return; fi
  elif ver_ge "$(installed_version "$cmd")" "$min"; then USE[$key]=have; return; fi
  v=$(packaged_version "$pkg")
  if [[ -n $v ]] && { [[ -z $min ]] || ver_ge "$v" "$min"; }; then USE[$key]=package; return; fi
  USE[$key]=skip
  [[ -n $source ]] || return 0
  OUTSIDE+=("$key|$name|${v:-none}|${min:+$min+}|$source")
}
check_tool nvim    "Neovim"      nvim        neovim          "$NVIM_MIN" "${NVIM_FILE:+github.com/neovim/neovim}"
check_tool tmux    "tmux"        tmux        tmux            "$TMUX_MIN" "${TMUX_FILE:+github.com/tmux/tmux-builds}"
check_tool ts      "tree-sitter" tree-sitter tree-sitter-cli "$TS_MIN"   "${TS_FILE:+github.com/tree-sitter/tree-sitter}"
check_tool lazygit "LazyGit"     lazygit     lazygit         ""          "${LAZYGIT_FILE:+github.com/jesseduffield/lazygit}"
if [[ $DISTRO == ubuntu ]]; then
  check_tool gh "GitHub CLI" gh gh "$GH_MIN" "cli.github.com (its official apt repo)"
else
  check_tool gh "GitHub CLI" gh gh "$GH_MIN" ""
fi
if ((GUI)); then
  if [[ $DISTRO == fedora ]]; then
    check_tool ghostty "Ghostty" ghostty ghostty "" "COPR scottames/ghostty (community package, not official)"
  else
    check_tool ghostty "Ghostty" ghostty ghostty "" ""
  fi
  if [[ -d $HOME/.local/share/fonts/HackNerdFont ]]; then USE[font]=have; else
    NAMES[font]="Hack Nerd Font" USE[font]=skip
    OUTSIDE+=("font|Hack Nerd Font|none||github.com/ryanoasis/nerd-fonts")
  fi
fi

if ((${#OUTSIDE[@]} == 0)); then
  info "nothing is needed from outside the packages"
else
  info "These are missing or too old in ${NAME:-$DISTRO}${VERSION_ID:+ $VERSION_ID}'s packages:"
  echo
  printf '    %s%-15s %-10s %-9s %s%s\n' "$bold" "Tool" "Packaged" "Needed" "Install from" "$reset"
  for row in "${OUTSIDE[@]}"; do
    IFS='|' read -r _ name has need source <<<"$row"
    printf '    %-15s %-10s %-9s %s\n' "$name" "$has" "${need:-any}" "$source"
  done
  echo
  info "GitHub downloads go to ~/.local; your system's own versions stay as they are."
  if ((ASSUME_YES)); then
    answer=y; info "--yes: installing all of them"
  elif ! has_tty; then
    answer=n; warn "no terminal to ask in, so they're skipped (use --yes to install them)"
  else
    ask "Install them? y = all, n = none, c = choose one by one" y
    answer=$REPLY
  fi
  for row in "${OUTSIDE[@]}"; do
    IFS='|' read -r key name _ _ source <<<"$row"
    case $answer in
      [yY]*) USE[$key]=outside ;;
      [cC]*) ask "$name from $source? y/n" y
             [[ $REPLY == [yY]* ]] && USE[$key]=outside ;;
    esac
  done
fi

# ---------------------------------------------------------------- 2. packages
step "Installing packages ($DISTRO)"
failed="couldn't install the packages (see above). Your configs weren't touched; run this again when it's fixed"
extra=()
[[ ${USE[nvim]} == package ]]          && extra+=(neovim)
[[ ${USE[nvim]} == skip ]] && ! have nvim && extra+=(neovim)   # you said no: the packaged one, without this config
[[ ${USE[ts]} == package ]]            && extra+=(tree-sitter-cli)
[[ ${USE[lazygit]} == package ]]       && extra+=(lazygit)
[[ ${USE[gh]} == package ]]            && extra+=(gh)
[[ ${USE[ghostty]:-} == package ]]     && extra+=(ghostty)
if ((GUI)) && ! have notify-send; then   # tmux's message when a long command ends
  if [[ $DISTRO == fedora ]]; then extra+=(libnotify); else extra+=(libnotify-bin); fi
fi
if [[ $DISTRO == fedora ]]; then
  have npm || extra+=(nodejs nodejs-npm)
  quiet $SUDO dnf install -y zsh git tmux fzf zoxide bat ripgrep fd-find podman gcc \
    curl unzip tar findutils fontconfig util-linux util-linux-script "${extra[@]}" || die "$failed"
  $SUDO dnf install -y lsd >/dev/null 2>&1 || warn "lsd not available (ls aliases fall back to ls)"
else
  quiet "${APT[@]}" install -y zsh git tmux fzf zoxide bat ripgrep fd-find podman gcc libc6-dev \
    curl wget unzip tar ca-certificates fontconfig bsdutils "${extra[@]}" || die "$failed"
  # without the "recommended" packages: npm alone would pull in hundreds
  have npm || quiet "${APT[@]}" install -y --no-install-recommends nodejs npm || die "$failed"
  "${APT[@]}" install -y lsd </dev/null >/dev/null 2>&1 || warn "lsd not available (ls aliases fall back to ls)"
  # Ubuntu names these commands batcat and fdfind; give them their usual names
  have batcat && ln -sfn "$(command -v batcat)" "$HOME/.local/bin/bat"
  have fdfind && ln -sfn "$(command -v fdfind)" "$HOME/.local/bin/fd"
fi
info "zsh, git, tmux, fzf, zoxide, bat, ripgrep, fd, podman, gcc, Node.js${extra[*]:+, ${extra[*]}}"

# --- the tools you said yes to
TMP=$(mktemp -d); trap 'rm -rf "$TMP"' EXIT
download() {  # download url sha256 file: only a file with the right checksum is kept
  local try
  for try in 1 2 3 4; do  # a stalled download continues where it stopped
    curl -fsSL -C - --connect-timeout 20 --speed-limit 1000 --speed-time 30 -o "$3" "$1" && break
    ((try < 4)) || return 1
    sleep 2
  done
  if ! echo "$2  $3" | sha256sum -c --status; then
    warn "wrong checksum for ${1##*/}, not using it"; rm -f "$3"; return 1
  fi
}
link_bin() {  # link a program into ~/.local/bin; a file of yours with that name goes to the backup
  local src=$1 dst="$HOME/.local/bin/$2"
  if [[ -e $dst || -L $dst ]] && [[ $(readlink "$dst" || true) != "$OPT_DIR/"* ]]; then
    mkdir -p "$BACKUP_DIR/.local/bin"
    mv "$dst" "$BACKUP_DIR/.local/bin/$2"
    info "your old ~/.local/bin/$2 is in ${BACKUP_DIR/#$HOME/~}"
  fi
  ln -sfn "$src" "$dst"
}
unpack() {  # unpack archive folder [tar options]: replaces the folder only when unpacking worked
  local archive=$1 dir=$2; shift 2
  rm -rf "$TMP/out"; mkdir -p "$TMP/out" "$OPT_DIR"
  case $archive in
    *.zip) unzip -q "$archive" -d "$TMP/out" || return 1 ;;
    *)     tar -xzf "$archive" -C "$TMP/out" "$@" || return 1 ;;
  esac
  rm -rf "$dir"; mv "$TMP/out" "$dir"
}
install_nvim() {
  local dir="$OPT_DIR/nvim-$NVIM_VERSION"
  download "https://github.com/neovim/neovim/releases/download/v$NVIM_VERSION/$NVIM_FILE" "$NVIM_SHA" "$TMP/nvim.tar.gz" &&
    unpack "$TMP/nvim.tar.gz" "$dir" --strip-components=1 &&
    "$dir/bin/nvim" --version >/dev/null && link_bin "$dir/bin/nvim" nvim
}
install_tmux() {  # the tmux project's own builds: one file, no libraries needed
  local dir="$OPT_DIR/tmux-$TMUX_VERSION"
  download "https://github.com/tmux/tmux-builds/releases/download/v$TMUX_VERSION/$TMUX_FILE" "$TMUX_SHA" "$TMP/tmux.tar.gz" &&
    unpack "$TMP/tmux.tar.gz" "$dir" &&
    "$dir/tmux" -V >/dev/null && link_bin "$dir/tmux" tmux
}
install_ts() {
  local dir="$OPT_DIR/tree-sitter-$TS_VERSION"
  download "https://github.com/tree-sitter/tree-sitter/releases/download/v$TS_VERSION/$TS_FILE" "$TS_SHA" "$TMP/ts.zip" &&
    unpack "$TMP/ts.zip" "$dir" && chmod +x "$dir/tree-sitter" &&
    "$dir/tree-sitter" --version >/dev/null && link_bin "$dir/tree-sitter" tree-sitter
}
install_lazygit() {
  local dir="$OPT_DIR/lazygit-$LAZYGIT_VERSION"
  download "https://github.com/jesseduffield/lazygit/releases/download/v$LAZYGIT_VERSION/$LAZYGIT_FILE" "$LAZYGIT_SHA" "$TMP/lazygit.tar.gz" &&
    unpack "$TMP/lazygit.tar.gz" "$dir" &&
    "$dir/lazygit" --version >/dev/null && link_bin "$dir/lazygit" lazygit
}
install_gh() {  # GitHub's own apt repo
  local key=/etc/apt/keyrings/githubcli-archive-keyring.gpg list=/etc/apt/sources.list.d/github-cli.list
  curl -fsSL --retry 3 -o "$TMP/gh.gpg" https://cli.github.com/packages/githubcli-archive-keyring.gpg || return 1
  $SUDO install -D -m 644 "$TMP/gh.gpg" "$key" || return 1
  echo "deb [arch=$(dpkg --print-architecture) signed-by=$key] https://cli.github.com/packages stable main" \
    | $SUDO tee "$list" >/dev/null || return 1
  if ! { quiet "${APT[@]}" update && quiet "${APT[@]}" install -y gh; }; then
    $SUDO rm -f "$list"; return 1   # never leave a broken repo behind
  fi
}
install_ghostty() {
  quiet $SUDO dnf install -y dnf-plugins-core && quiet $SUDO dnf copr enable -y scottames/ghostty &&
    quiet $SUDO dnf install -y ghostty
}
install_font() {
  local dir="$HOME/.local/share/fonts/HackNerdFont"
  curl -fsSL --retry 3 -o "$TMP/Hack.zip" https://github.com/ryanoasis/nerd-fonts/releases/latest/download/Hack.zip &&
    unzip -q -o "$TMP/Hack.zip" -d "$TMP/font" && mkdir -p "${dir%/*}" && mv "$TMP/font" "$dir" &&
    fc-cache -f "$dir" >/dev/null
}
if ((${#OUTSIDE[@]})); then
  step "Installing the tools from outside the packages"
  for row in "${OUTSIDE[@]}"; do
    IFS='|' read -r key name _ _ source <<<"$row"
    [[ ${USE[$key]} == outside ]] || { info "$name: skipped"; continue; }
    if "install_$key"; then info "$name"; else
      warn "$name: couldn't install it from $source"
      USE[$key]=failed
    fi
  done
fi
hash -r
# this Neovim config needs a new Neovim; without it, your own config stays where it is
NVIM_OK=1
if ! ver_ge "$(installed_version nvim)" "$NVIM_MIN"; then
  NVIM_OK=0
  kept=()
  for rel in "${LINKS[@]}"; do [[ $rel == .config/nvim ]] || kept+=("$rel"); done
  LINKS=("${kept[@]}")
fi

# ---------------------------------------------------------------- 3. repo
step "Getting the dotfiles"
if [[ -n $here ]]; then
  info "using $DOTFILES_DIR"
elif [[ -d $DOTFILES_DIR/.git ]]; then
  git -C "$DOTFILES_DIR" pull -q --ff-only || warn "couldn't update $DOTFILES_DIR (local changes?), using it as is"
  info "updated ${DOTFILES_DIR/#$HOME/~}"
else
  for try in 1 2 3; do  # a flaky connection shouldn't end the whole run
    git clone -q --depth 1 "$REPO_URL" "$DOTFILES_DIR" && break   # if it fails, Git cleans up after itself
    (( try < 3 )) || die "couldn't download the dotfiles (check your connection and run this again)"
    warn "download failed, trying again ($((try + 1))/3)"; sleep 3
  done
  info "cloned to ${DOTFILES_DIR/#$HOME/~}"
fi

# ---------------------------------------------------------------- 4. backup + links
step "Backing up your current configs"
# Tmuxifier's layouts have their own folder now. The first time, copy yours out of the plugin's folder, so they still load
if [[ ! -d $HOME/.config/tmux/layouts ]]; then
  copied=0
  for f in "$HOME"/.config/tmux/plugins/tmuxifier/layouts/*.{window,session}.sh; do
    [[ -f $f ]] || continue
    mkdir -p "$HOME/.config/tmux/layouts"
    cp "$f" "$HOME/.config/tmux/layouts/"
    copied=$((copied + 1))
  done
  if ((copied)); then info "your Tmuxifier layouts ($copied): copied to ~/.config/tmux/layouts"; fi
fi
backed_up=0
for rel in "${LINKS[@]}"; do
  target="$HOME/$rel"
  [[ -e $target || -L $target ]] || continue
  [[ -e $DOTFILES_DIR/$rel ]] || continue   # nothing to put in its place: yours stays
  # already linked to these dotfiles? nothing to back up
  if [[ -L $target && $(readlink -f "$target") == "$DOTFILES_DIR/"* ]]; then continue; fi
  if [[ -d $target && ! -L $target ]] && [[ -z $(find "$target" -mindepth 1 ! -type d ! -lname "$DOTFILES_DIR/*" -print -quit) ]]; then
    continue  # a folder that only holds our own links
  fi
  mkdir -p "$BACKUP_DIR/$(dirname "$rel")"
  mv "$target" "$BACKUP_DIR/$rel"   # moved, so old files never mix with the new configs
  info "$rel"
  backed_up=1
done
if ((backed_up)); then info "saved in ${BACKUP_DIR/#$HOME/~}"; else info "nothing to back up"; fi

step "Linking configs"
link_file() {  # link one file, replacing whatever is there (it's in the backup)
  local src=$1 dst=$2
  [[ -L $dst && $(readlink "$dst") == "$src" ]] && return 0
  mkdir -p "$(dirname "$dst")"
  rm -rf "$dst"
  ln -s "$src" "$dst"
}
for rel in "${LINKS[@]}"; do
  src="$DOTFILES_DIR/$rel"
  [[ -e $src ]] || continue
  if [[ -d $src ]]; then
    # link file by file into a real folder, so plugins and caches never end up in the repo
    if [[ -L $HOME/$rel ]]; then rm -f "$HOME/$rel"; fi
    while IFS= read -r -d '' f; do
      link_file "$f" "$HOME/$rel/${f#"$src"/}"
    done < <(find "$src" -type f -print0)
  else
    link_file "$src" "$HOME/$rel"
  fi
  info "$rel"
done

# ---------------------------------------------------------------- 5. prompt
step "Choosing your prompt"
mkdir -p "$STATE_DIR"
current=$(cat "$STATE_DIR/prompt" 2>/dev/null || true)
if [[ -z $PROMPT_CHOICE ]]; then
  if [[ -n $current ]]; then
    PROMPT_CHOICE=$current
    info "keeping $current (change it with --prompt)"
  else
    info "All three look exactly the same:"
    info "  1) Powerlevel10k  (fast; on very limited support: no new features, most bugs won't be fixed)"
    info "  2) Starship       (actively maintained; installed from starship.rs)"
    info "  3) Oh My Posh     (actively maintained; installed from ohmyposh.dev)"
    ask "Pick 1, 2 or 3" 1
    case $REPLY in 2|starship) PROMPT_CHOICE=starship ;; 3|oh-my-posh) PROMPT_CHOICE=oh-my-posh ;; *) PROMPT_CHOICE=powerlevel10k ;; esac
  fi
fi
case $PROMPT_CHOICE in
  p10k|powerlevel10k) PROMPT_CHOICE=powerlevel10k ;;  # installed by zinit on the first zsh start
  starship)
    have starship || curl -fsSL https://starship.rs/install.sh | sh -s -- -y -b "$HOME/.local/bin" >/dev/null ;;
  oh-my-posh|omp)
    PROMPT_CHOICE=oh-my-posh
    have oh-my-posh || curl -fsSL https://ohmyposh.dev/install.sh | bash -s -- -d "$HOME/.local/bin" >/dev/null ;;
  *) die "unknown prompt: $PROMPT_CHOICE (use powerlevel10k, starship or oh-my-posh)" ;;
esac
echo "$PROMPT_CHOICE" > "$STATE_DIR/prompt"
info "prompt: $PROMPT_CHOICE"

# ---------------------------------------------------------------- 6. git identity
step "Git"
[[ -n $GIT_NAME ]]  || GIT_NAME=$(git config --global user.name  || true)
[[ -n $GIT_EMAIL ]] || GIT_EMAIL=$(git config --global user.email || true)
[[ -n $GIT_NAME ]]  || { ask "Your name for Git commits" ""; GIT_NAME=$REPLY; }
[[ -n $GIT_EMAIL ]] || { ask "Your email for Git commits" ""; GIT_EMAIL=$REPLY; }
[[ -n $GIT_NAME ]]  && git config --global user.name "$GIT_NAME"
[[ -n $GIT_EMAIL ]] && git config --global user.email "$GIT_EMAIL"
git config --global init.defaultBranch main
info "${GIT_NAME:-"(no name set)"} <${GIT_EMAIL:-"no email set"}>, default branch main"

# ---------------------------------------------------------------- 7. plugins, shell
step "Plugins"
TPM="$HOME/.config/tmux/plugins/tpm"
[[ -d $TPM ]] || git clone -q --depth 1 https://github.com/tmux-plugins/tpm "$TPM"
# in a tmux server of its own: a tmux you already have running doesn't know the new config yet
if env -u TMUX TMUX_TMPDIR="$TMP" timeout 300 "$TPM/bin/install_plugins" >/dev/null 2>&1; then
  info "tmux plugins"
else
  warn "tmux plugins: some didn't install; press Ctrl-Space then I inside tmux to finish"
fi
# start zsh once (in a pseudo-terminal, up to its first prompt) so zinit downloads every plugin
# and the prompt now, instead of on your first login
slow=0
if have script; then
  printf 'exit\n' | TERM=${TERM:-xterm-256color} timeout 300 script -qec 'zsh -i' /dev/null >/dev/null 2>&1 || slow=$?
else
  timeout 300 zsh -ic 'exit' </dev/null >/dev/null 2>&1 || slow=$?
fi
# Powerlevel10k's gitstatusd helper (otherwise it's downloaded, with a message, on your first prompt)
gitstatus_install="$HOME/.local/share/zinit/plugins/romkatv---powerlevel10k/gitstatus/install"
if [[ $PROMPT_CHOICE == powerlevel10k && -f $gitstatus_install ]]; then
  timeout 120 sh "$gitstatus_install" >/dev/null 2>&1 || true
fi
if ((slow != 124)); then info "zsh plugins"; else   # 124 = it ran out of time
  warn "zsh plugins: slow connection; the rest download when you first start zsh"
fi

zsh_path=$(command -v zsh)
if [[ $(getent passwd "$USER" | cut -d: -f7) != "$zsh_path" ]]; then
  step "Making zsh your shell"
  $SUDO chsh -s "$zsh_path" "$USER" && info "done (log out and back in)" || warn "run: chsh -s $zsh_path"
fi

printf '\n%s✓ dev environment ready%s\n' "$green$bold" "$reset"
printf '  Start a new terminal, or run: exec zsh\n'
if ((backed_up)); then printf '  Your old configs are in %s\n' "${BACKUP_DIR/#$HOME/~}"; fi
# an older tmux that is still running stays the old one until its last session is closed
running=$(tmux display-message -p '#{version}' 2>/dev/null | grep -oE '[0-9]+(\.[0-9]+)+' | head -n1 || true)
if [[ -n $running ]] && ! ver_ge "$running" "$TMUX_MIN" && ver_ge "$(installed_version tmux)" "$TMUX_MIN"; then
  printf '  tmux %s is still running: the new one starts when you have closed all your tmux sessions\n' "$running"
fi

if ((NVIM_OK)); then
  printf '\n  Neovim %s: the first start downloads the plugins; then run :MasonToolsInstall once\n' "$(installed_version nvim)"
else
  printf '\n  %s!%s Neovim: this config needs %s or newer, so it was not linked; your own Neovim config was not touched\n' "$yellow" "$reset" "$NVIM_MIN"
fi
missing=0
for key in nvim tmux ts lazygit gh ghostty font; do
  [[ ${USE[$key]:-} == skip || ${USE[$key]:-} == failed ]] || continue
  case $key in
    nvim)    why="no Neovim setup from these dotfiles" ;;
    tmux)    why="$TMUX_MIN or newer, for floating panes and the message when a command ends"; NAMES[tmux]="newer tmux" ;;
    ts)      why="Neovim can't install new language parsers" ;;
    lazygit) why="Space l g in Neovim won't open it" ;;
    gh)      why="no gh command" ;;
    ghostty) why="use another terminal" ;;
    font)    why="icons need a Nerd Font" ;;
  esac
  ((missing)) || printf '\n  Not installed:\n'
  missing=1
  printf '    %-15s %s\n' "${NAMES[$key]}" "$why"
done
if ((missing)); then printf '  To add them later, run this script again.\n'; fi
exit 0
}
