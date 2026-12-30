#!/usr/bin/env bash

######################################################################
#        ______          __     ____                 __  ______      #
#       / ____/___  ____/ /__  / __ \____  _____    / / / / __ \     #
#      / /   / __ \/ __  / _ \/ / / / __ \/ ___/   / /_/ / / / /     #
#     / /___/ /_/ / /_/ /  __/ /_/ / /_/ (__  )   / __  / /_/ /      #
#     \____/\____/\__,_/\___/\____/ .___/____/   /_/ /_/\___\_\      #
#                                /_/                                 #
######################################################################

# CodeOps HQ dotfiles: one command, a full developer environment (Fedora and Ubuntu),
# and with --desktop the whole Sway desktop too (Fedora).
#
#   bash <(curl -fsSL https://raw.githubusercontent.com/CodeOpsHQ/dotfiles/main/bootstrap.sh)
#   bash <(curl -fsSL https://raw.githubusercontent.com/CodeOpsHQ/dotfiles/main/bootstrap.sh) --desktop
#
# What it does, in order:
#   1. checks which tools your distro's packages can provide. If one is missing or too old, it shows
#      a list and asks before it installs anything from outside them (GitHub releases, other repos)
#   2. asks the rest: your Git name and email (they're never stored in this repo) and which prompt you want
#      (Powerlevel10k, Starship or Oh My Posh; all three look the same). After that you can walk away
#   3. installs the tools: dnf (Fedora) or apt (Ubuntu), plus the ones you said yes to
#   4. clones this repo to ~/dotfiles (or updates it). A ~/dotfiles of your own is never touched: then it stops at the start
#   5. moves every config it's about to replace to   ~/.dotfiles-backup/<date>/   and links the new ones
#   6. installs the tmux and zsh plugins, makes zsh your shell
# With --desktop it also installs Sway, Waybar, Rofi, notifications and a lock screen, and writes one file for
# this machine (keyboard layout, browser, file manager). Your current desktop stays: you choose at the login screen.
# Your configs aren't touched until every tool is installed. Safe to run again: it skips what's done.
#
# Options: --prompt powerlevel10k|starship|oh-my-posh   --name "Your Name"   --email you@example.com
#          --yes (no questions: use defaults, and yes to the tools from outside your distro's packages)
#          --desktop (Fedora only: the Sway desktop as well)
#          --report you@example.com (email a report at the end, through your own Brevo account; the key comes
#            from $BREVO_API_KEY, or the script asks for it. --report-from: a sender you verified in Brevo)
#          --undo (take these configs out again and put your old ones back; the programs stay installed)
#          --no-gui (skip Ghostty and the Nerd Font)
set -euo pipefail
{ # one block, so bash reads the whole script before it runs any of it: a download that breaks halfway does nothing
USER=${USER:-$(id -un)}
# a stalled download (bad Wi-Fi, a slow mirror) gives up after 30 s instead of hanging forever
export GIT_HTTP_LOW_SPEED_LIMIT=1000 GIT_HTTP_LOW_SPEED_TIME=30
export GIT_TERMINAL_PROMPT=0   # git gives an error instead of waiting for a user name

REPO_URL="${DOTFILES_REPO:-https://github.com/CodeOpsHQ/dotfiles.git}"
DOTFILES_DIR="${DOTFILES_DIR:-$HOME/dotfiles}"
OPT_DIR="$HOME/.local/opt"
STATE_DIR="${XDG_STATE_HOME:-$HOME/.local/state}/dotfiles"
BACKUP_DIR="$HOME/.dotfiles-backup/$(date +%Y-%m-%d_%H%M%S)"

# The dev-environment configs this script manages (paths relative to $HOME and to the repo).
# The desktop configs (DESKTOP_LINKS) are only touched with --desktop.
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
DESKTOP_LINKS=(
  .config/sway
  .config/waybar
  .config/rofi
  .config/dunst
  .config/swaylock
  .config/backgrounds
)
# These two only fit my laptop (its screens and its lid). Sway picks your own screen's resolution without them.
MY_LAPTOP_ONLY=(.config/sway/config.d/outputs.conf .config/sway/config.d/clamshell.conf)
# Written once for this machine, then it's yours: the script never changes or replaces it.
LOCAL_CONF=.config/sway/local.conf

# Tools from GitHub, used only when your distro has no version that works, and only after you say yes.
# Fixed versions, tested with this config. The checksums are the ones GitHub shows on each release page.
NVIM_MIN=0.13      NVIM_VERSION=0.13.0
TMUX_MIN=3.8       TMUX_VERSION=3.8a
TS_MIN=0.26.1      TS_VERSION=0.27.3
GH_MIN=2.47
LAZYGIT_VERSION=0.69.0
# For the desktop: autotiling 1.9.4 (one Python file) and the Fira Sans font, both at a fixed commit
AUTOTILING_COMMIT=2a29a9b37c41f62f49478a160d42c44f7529a61c
AUTOTILING_SHA=d30b0724730e1c9e8c1654558d7257b7d57893dba17c9244200e8445f083862f
FIRA_COMMIT=413dae4776d9fd4fdda7651041994200d1d87a76
FIRA_FILES=(  # file sha256
  "Regular c29556a2719bf613ef3d5e070e40d903a8965d9c081beca1375dc1e6e0f93c23"
  "Medium cbc1842cbed8c1d1146ba7c9db97d8f28c9bedfd25f41c5b0e1259ca48622328"
  "SemiBold db0321f83eb3e9f527b8af384a1b3fefdc1039cf2b06fd39b3f61492bda9561c"
  "Bold a4d8e149ecdd4874a0726eb0af894488b3b31c423d6b0017c8f415ed1b795b45"
)
BREVO_API="${BREVO_API:-https://api.brevo.com/v3/smtp/email}"   # only used with --report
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

PROMPT_CHOICE="" GIT_NAME="" GIT_EMAIL="" ASSUME_YES=0 GUI=auto DESKTOP=0 UNDO=0 REPORT_TO="" REPORT_FROM=""
while (($#)); do
  case $1 in
    --prompt) PROMPT_CHOICE=$2; shift ;;
    --name)   GIT_NAME=$2; shift ;;
    --email)  GIT_EMAIL=$2; shift ;;
    --yes|-y) ASSUME_YES=1 ;;
    --no-gui) GUI=0 ;;
    --desktop) DESKTOP=1 ;;
    --report)  REPORT_TO=${2:?--report needs an email address}; shift ;;
    --report-from) REPORT_FROM=${2:?--report-from needs an email address}; shift ;;
    --undo)    UNDO=1 ;;
    -h|--help) sed -n '/^# CodeOps HQ/,/^#          --no-gui/s/^# \{0,1\}//p' "${BASH_SOURCE[0]}"; exit 0 ;;
    *) echo "unknown option: $1" >&2; exit 1 ;;
  esac
  shift
done

# ---------------------------------------------------------------- helpers
bold=$'\e[1m' green=$'\e[32m' yellow=$'\e[33m' red=$'\e[31m' reset=$'\e[0m'
step() { CURRENT_STEP=$*; printf '\n%s==>%s %s%s%s\n' "$green" "$reset" "$bold" "$*" "$reset"; }
info() { printf '    %s\n' "$*"; }
warn() { printf '    %s!%s %s\n' "$yellow" "$reset" "$*"; }
die()  { LAST_ERROR=$*; printf '%sx%s %s\n' "$red" "$reset" "$*" >&2; exit 1; }
have() { command -v "$1" >/dev/null 2>&1; }
short() { local tilde='~'; printf '%s' "${1/#$HOME/$tilde}"; }   # /home/you/dotfiles -> ~/dotfiles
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

here=$(cd "$(dirname "${BASH_SOURCE[0]}")" 2>/dev/null && pwd || true)
if [[ -n $here && -f $here/bootstrap.sh && -d $here/.git ]]; then DOTFILES_DIR=$here; else here=""; fi

printf '%sCodeOps HQ dotfiles%s · %s\n' "$bold" "$reset" "${NAME:-$DISTRO}${VERSION_ID:+ $VERSION_ID}"

# You may have a ~/dotfiles of your own. Only a copy of this repo is used; anything else is never touched
address() { sed -E 's#^(https?://|ssh://)?([^@/]*@)?##; s#^([^/:]+):#\1/#; s#(\.git)?/*$##' <<<"${1,,}"; }   # https or ssh: the same
if [[ -z $here && -n $(ls -A "$DOTFILES_DIR" 2>/dev/null) ]]; then
  origin=$(sed -n '/^\[remote "origin"\]/,/^\[/s/^[[:space:]]*url = //p' "$DOTFILES_DIR/.git/config" 2>/dev/null | head -n 1 || true)
  if [[ $(address "$origin") != "$(address "$REPO_URL")" ]]; then
    info "There is already a $(short "$DOTFILES_DIR"), and it isn't a copy of $(address "$REPO_URL")."
    info "Rename it, or use another folder: put DOTFILES_DIR=~/codeopshq-dotfiles in front of the command."
    die "stopped, nothing was changed"
  fi
fi

# ---------------------------------------------------------------- --undo
if ((UNDO)); then
  step "Taking these configs out"
  changed=0
  for rel in "${LINKS[@]}" "${DESKTOP_LINKS[@]}"; do
    target="$HOME/$rel"
    if [[ -L $target ]]; then
      [[ $(readlink "$target") == "$DOTFILES_DIR/"* ]] || continue
      rm -f "$target"
    elif [[ -d $target && -n $(find "$target" -lname "$DOTFILES_DIR/*" -print -quit) ]]; then
      find "$target" -lname "$DOTFILES_DIR/*" -delete
      find "$target" -type d -empty -delete
      if [[ -d $target ]]; then   # what's left isn't from this repo (your own files, plugin data): keep it
        mkdir -p "$BACKUP_DIR/$(dirname "$rel")"
        mv "$target" "$BACKUP_DIR/$rel"
      fi
    else
      continue
    fi
    changed=1
    # your newest backup of it (a backup that only holds links to this repo isn't yours)
    from=""
    while IFS= read -r b; do
      [[ $b != "$BACKUP_DIR" ]] && [[ -e $b/$rel || -L $b/$rel ]] || continue
      [[ -z $(find "$b/$rel" -lname "$DOTFILES_DIR/*" -print -quit) ]] || continue
      from=$b; break
    done < <(find "$HOME/.dotfiles-backup" -mindepth 1 -maxdepth 1 -type d 2>/dev/null | sort -r)
    if [[ -n $from ]]; then
      mkdir -p "$(dirname "$target")"
      cp -a "$from/$rel" "$target"
      info "$rel: yours is back"
    else
      info "$rel: removed (you had none)"
    fi
  done
  ((changed)) || info "nothing to take out"
  if [[ -s $STATE_DIR/gsettings ]]; then   # theme, dark mode and cursor, as they were before Sway
    while read -r key value; do
      gsettings set org.gnome.desktop.interface "$key" "$value" 2>/dev/null || true
    done < "$STATE_DIR/gsettings"
    rm -f "$STATE_DIR/gsettings"
    info "theme and cursor settings: yours are back"
  fi
  if [[ -s $STATE_DIR/old-shell ]]; then
    old_shell=$(<"$STATE_DIR/old-shell")
    if [[ -x $old_shell && $(getent passwd "$USER" | cut -d: -f7) != "$old_shell" ]]; then
      $SUDO chsh -s "$old_shell" "$USER" >/dev/null && info "your shell is $old_shell again"
    fi
    rm -f "$STATE_DIR/old-shell"
  fi
  printf '\n%s✓ your old setup is back%s\n' "$green$bold" "$reset"
  printf '  Log out and back in to finish.\n'
  [[ -d $BACKUP_DIR ]] && printf '  Files that were not from these dotfiles are in %s\n' "$(short "$BACKUP_DIR")"
  if [[ -s $STATE_DIR/packages ]]; then
    printf '  The programs are still installed. To remove them too (it shows the list and asks first):\n'
    # shellcheck disable=SC2016   # printed for you to copy, not run here
    printf '    sudo %s remove $(cat %s)\n' "$([[ $DISTRO == fedora ]] && echo dnf || echo apt-get)" "$(short "$STATE_DIR/packages")"
    [[ ! -s $STATE_DIR/extras ]] || sort -u "$STATE_DIR/extras" | sed 's/^/    /'
  fi
  exit 0
fi

if ((DESKTOP)); then
  [[ $DISTRO == fedora ]] || die "--desktop is for Fedora only for now. Without it you get the terminal setup"
  GUI=1
  LINKS+=("${DESKTOP_LINKS[@]}")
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
if ((DESKTOP)); then
  check_tool autotiling "autotiling" autotiling autotiling "" "github.com/nwg-piotr/autotiling"
  if [[ -n $(fc-list 'Fira Sans' 2>/dev/null) ]]; then USE[fira]=have; else
    NAMES[fira]="Fira Sans" USE[fira]=skip
    OUTSIDE+=("fira|Fira Sans font|none||github.com/google/fonts")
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

# ---------------------------------------------------------------- 2. questions first, so you can walk away
step "Your choices"
current=$(cat "$STATE_DIR/prompt" 2>/dev/null || true)
if [[ -z $PROMPT_CHOICE ]]; then
  if [[ -n $current ]]; then
    PROMPT_CHOICE=$current
    info "prompt: keeping $current (change it with --prompt)"
  elif ((ASSUME_YES)); then
    PROMPT_CHOICE=powerlevel10k
  else
    info "Which prompt? All three look exactly the same:"
    info "  1) Powerlevel10k  (fast; on very limited support: no new features, most bugs won't be fixed)"
    info "  2) Starship       (actively maintained; installed from starship.rs)"
    info "  3) Oh My Posh     (actively maintained; installed from ohmyposh.dev)"
    ask "Pick 1, 2 or 3" 1
    case $REPLY in 2|starship) PROMPT_CHOICE=starship ;; 3|oh-my-posh) PROMPT_CHOICE=oh-my-posh ;; *) PROMPT_CHOICE=powerlevel10k ;; esac
  fi
fi
case $PROMPT_CHOICE in
  p10k|powerlevel10k) PROMPT_CHOICE=powerlevel10k ;;
  starship) ;;
  oh-my-posh|omp) PROMPT_CHOICE=oh-my-posh ;;
  *) die "unknown prompt: $PROMPT_CHOICE (use powerlevel10k, starship or oh-my-posh)" ;;
esac
if have git; then
  [[ -n $GIT_NAME ]]  || GIT_NAME=$(git config --global user.name  || true)
  [[ -n $GIT_EMAIL ]] || GIT_EMAIL=$(git config --global user.email || true)
fi
[[ -n $GIT_NAME ]]  || { ask "Your name for Git commits" ""; GIT_NAME=$REPLY; }
[[ -n $GIT_EMAIL ]] || { ask "Your email for Git commits" ""; GIT_EMAIL=$REPLY; }
if [[ -n $REPORT_TO ]]; then
  [[ -n $REPORT_FROM ]] || { ask "Send the report from (a sender you verified in Brevo)" "$REPORT_TO"; REPORT_FROM=$REPLY; }
  if [[ -z ${BREVO_API_KEY:-} ]] && has_tty; then
    read -r -s -p "    Your Brevo API key (hidden, never saved): " BREVO_API_KEY </dev/tty || true; echo
  fi
  if [[ -n ${BREVO_API_KEY:-} ]]; then
    export -n BREVO_API_KEY   # only this script can read it now, not the programs it starts
    info "report: to $REPORT_TO, from $REPORT_FROM"
  else
    REPORT_TO=""; warn "no Brevo API key, so there will be no report"
  fi
fi
if [[ -n $SUDO ]]; then
  sudo -v || die "sudo is needed to install packages (nothing was changed)"
  # keep sudo awake, so it doesn't ask again halfway while you're away
  ( while sleep 50; do sudo -n -v 2>/dev/null || exit; done ) &
  SUDO_KEEPER=$!
fi

# ---------------------------------------------------------------- the report and the clean-up at the end
TMP=$(mktemp -d)
esc() { sed 's/&/\&amp;/g; s/</\&lt;/g; s/>/\&gt;/g' <<<"$*"; }
report_row() { printf '<tr><td style="padding:4px 14px 4px 0;color:#7aa2f7;white-space:nowrap;vertical-align:top">%s</td><td style="padding:4px 0">%s</td></tr>' "$1" "$2"; }
report_head() { printf '<p style="margin:22px 0 6px;color:#9ece6a;font-weight:bold">%s</p>' "$1"; }
report_html() {  # report_html ok|failed -> the email, in the desktop's own colors
  local table='<table role="presentation" style="border-collapse:collapse;font-size:15px;line-height:1.5;color:#c0caf5">'
  local color="#9ece6a" title="Your setup is ready"
  ((DESKTOP)) && title="Your desktop is ready"
  [[ $1 == ok ]] || { color="#f7768e"; title="The setup stopped"; }
  printf '<div style="background:#16161e;padding:24px 12px;font-family:Arial,sans-serif">'
  printf '<div style="max-width:560px;margin:0 auto;background:#1a1b26;border:2px solid #7aa2f7;border-radius:10px;padding:22px 26px;color:#c0caf5;font-size:15px;line-height:1.5">'
  printf '<p style="margin:0;font-size:22px;font-weight:bold;color:%s">%s</p>' "$color" "$title"
  printf '<p style="margin:4px 0 0;color:#a9b1d6">%s · %s · %d min %d s</p>' "$(esc "$HOSTNAME")" "$(esc "${NAME:-$DISTRO} ${VERSION_ID:-}")" $((SECONDS / 60)) $((SECONDS % 60))
  if [[ $1 != ok ]]; then
    report_head "Where it stopped"
    printf '<p style="margin:0">%s</p>' "$(esc "$CURRENT_STEP")"
    [[ -z ${LAST_ERROR:-} ]] || printf '<p style="margin:6px 0 0;color:#a9b1d6">%s</p>' "$(esc "${LAST_ERROR^}")"
    printf '<p style="margin:14px 0 0">Run the same command again: it skips what is already done.</p>'
  else
    if ((DESKTOP)); then
      report_head "Next"
      printf '<p style="margin:0">Log out. On the login screen, click your name, choose <b>Sway</b> from the gear at the bottom right, and log in.</p>'
      report_head "Your first keys (Super is the Windows key)"
      printf '%s' "$table"
      report_row "Super + Enter" "Terminal"
      report_row "Super + D" "Open an app"
      report_row "Super + 1 to 9" "Go to a workspace"
      report_row "Super + Shift + 1 to 9" "Send the window there"
      report_row "Super + Shift + Q" "Close the window"
      report_row "Super + P" "Lock, suspend, log out, shut down"
      printf '</table>'
    fi
    report_head "What changed"
    printf '%s' "$table"
    report_row "Installed" "$new_packages packages${from_outside:+, plus $(esc "$from_outside")}"
    if ((backed_up)); then report_row "Your old configs" "$(esc "$(short "$BACKUP_DIR")")"
    elif [[ -d ${BACKUP_DIR%/*} ]]; then report_row "Your old configs" "$(esc "$(short "${BACKUP_DIR%/*}")")"   # from an earlier run
    else report_row "Your old configs" "you had none to back up"; fi
    [[ -z $not_installed ]] || report_row "Not installed" "$(esc "$not_installed")"
    report_row "Undo everything" "<code style=\"color:#ff9e64\">$(esc "$(short "$DOTFILES_DIR")")/bootstrap.sh --undo</code>"
    printf '</table>'
  fi
  printf '</div></div>'
}
email() {  # email subject html-file -> the whole message as JSON
  jq -n --arg from "$REPORT_FROM" --arg to "$REPORT_TO" --arg subject "$1" --rawfile html "$2" \
    '{sender: {name: "Desktop setup", email: $from}, to: [{email: $to}], subject: $subject, htmlContent: $html}'
}
send() {  # sends the message it gets: one request to Brevo. The key never shows in the process list
  curl -sS --fail-with-body --max-time 30 "$BREVO_API" \
    -H @<(printf 'api-key: %s' "$BREVO_API_KEY") -H 'content-type: application/json' --data-binary @-
}
why_not() {  # Brevo's own words, or curl's ("could not resolve host")
  local text
  text=$(jq -r '.message // empty' <<<"$1" 2>/dev/null || true)
  [[ -n $text ]] || text=$(sed -n 's/^curl: ([0-9]*) //p' "$TMP/curl-error" | head -n 1)
  echo "${text:-no answer}"
}
send_report() {  # send_report ok|failed
  local answer subject="$HOSTNAME is ready"
  [[ -n $REPORT_TO ]] || return 0
  [[ $1 == ok ]] || subject="$HOSTNAME: the setup stopped"
  report_html "$1" > "$TMP/report.html"
  if answer=$(email "$subject" "$TMP/report.html" | send 2>"$TMP/curl-error"); then
    info "report sent to $REPORT_TO"
  else
    warn "the report wasn't sent: $(why_not "$answer")"
  fi
}
finish() {
  local rc=$?
  trap - EXIT
  if ((rc)); then send_report failed; fi
  [[ -z ${SUDO_KEEPER:-} ]] || kill "$SUDO_KEEPER" 2>/dev/null || true
  rm -rf "$TMP"
  exit "$rc"
}
trap finish EXIT
packages() { if [[ $DISTRO == fedora ]]; then rpm -qa --qf '%{NAME}\n'; else dpkg-query -W -f '${Package}\n'; fi | sort -u; }
packages > "$TMP/packages-before"

if [[ -n $REPORT_TO ]]; then   # is the key right? Better to know now than when you're away
  install_jq() { if [[ $DISTRO == fedora ]]; then quiet $SUDO dnf install -y jq; else quiet "${APT[@]}" install -y jq; fi; }
  have jq || install_jq || die "the report needs jq, and it couldn't be installed"
  echo "Key check" > "$TMP/check.html"
  while :; do   # the extra header is Brevo's test mode: it answers, but no email goes out
    if answer=$(email "Key check" "$TMP/check.html" | jq '.headers = {"X-Sib-Sandbox": "drop"}' | send 2>"$TMP/curl-error"); then
      info "Brevo accepted the key (a test, no email was sent)"; break
    fi
    warn "Brevo: $(why_not "$answer")"
    BREVO_API_KEY=""
    if has_tty; then read -r -s -p "    Your Brevo API key again (or just Enter: no report): " BREVO_API_KEY </dev/tty || true; echo; fi
    [[ -n $BREVO_API_KEY ]] || { REPORT_TO=""; warn "there will be no report"; break; }
  done
fi
info "No more questions. The rest runs on its own."

# ---------------------------------------------------------------- 3. packages
step "Installing packages ($DISTRO)"
failed="couldn't install the packages (see above). Your configs weren't touched; run this again when it's fixed"
extra=()
[[ ${USE[nvim]} == package ]]          && extra+=(neovim)
[[ ${USE[nvim]} == skip ]] && ! have nvim && extra+=(neovim)   # you said no: the packaged one, without this config
[[ ${USE[ts]} == package ]]            && extra+=(tree-sitter-cli)
[[ ${USE[lazygit]} == package ]]       && extra+=(lazygit)
[[ ${USE[gh]} == package ]]            && extra+=(gh)
[[ ${USE[ghostty]:-} == package ]]     && extra+=(ghostty)
if ((DESKTOP)); then
  extra+=(sway sway-config-fedora waybar rofi dunst libnotify jq swaylock swayidle foot python3-i3ipc
    fontawesome-7-free-fonts cliphist wl-clipboard wtype pavucontrol pulseaudio-utils brightnessctl playerctl
    psmisc htop nm-connection-editor)   # the last line: what the bar's buttons open
elif ((GUI)) && ! have notify-send; then   # tmux's message when a long command ends
  if [[ $DISTRO == fedora ]]; then extra+=(libnotify); else extra+=(libnotify-bin); fi
fi
if [[ $DISTRO == fedora ]]; then
  if ((DESKTOP)) && rpm -q --quiet sway-config-upstream; then   # "dnf install sway" picks this one; Fedora's starts the bar
    quiet $SUDO dnf swap -y sway-config-upstream sway-config-fedora || die "$failed"
  fi
  have npm || extra+=(nodejs nodejs-npm)
  quiet $SUDO dnf install -y zsh git tmux fzf zoxide bat ripgrep fd-find podman gcc \
    curl unzip tar xz findutils fontconfig util-linux util-linux-script "${extra[@]}" || die "$failed"
  $SUDO dnf install -y lsd >/dev/null 2>&1 || warn "lsd not available (ls aliases fall back to ls)"
else
  quiet "${APT[@]}" install -y zsh git tmux fzf zoxide bat ripgrep fd-find podman gcc libc6-dev \
    curl wget unzip tar xz-utils ca-certificates fontconfig bsdutils "${extra[@]}" || die "$failed"
  # without the "recommended" packages: npm alone would pull in hundreds
  have npm || quiet "${APT[@]}" install -y --no-install-recommends nodejs npm || die "$failed"
  "${APT[@]}" install -y lsd </dev/null >/dev/null 2>&1 || warn "lsd not available (ls aliases fall back to ls)"
  # Ubuntu names these commands batcat and fdfind; give them their usual names
  have batcat && ln -sfn "$(command -v batcat)" "$HOME/.local/bin/bat"
  have fdfind && ln -sfn "$(command -v fdfind)" "$HOME/.local/bin/fd"
fi
info "zsh, git, tmux, fzf, zoxide, bat, ripgrep, fd, podman, gcc, Node.js${extra[*]:+, ${extra[*]}}"

# --- the tools you said yes to
fetch() {  # fetch url file: a stalled download continues where it stopped, and gives up after 4 tries
  local try
  for try in 1 2 3 4; do
    curl -fsSL -C - --connect-timeout 20 --speed-limit 1000 --speed-time 30 -o "$2" "$1" && return 0
    sleep 2
  done
  return 1
}
download() {  # download url sha256 file: only a file with the right checksum is kept
  fetch "$1" "$3" || return 1
  if ! echo "$2  $3" | sha256sum -c --status; then
    warn "wrong checksum for ${1##*/}, not using it"; rm -f "$3"; return 1
  fi
}
link_bin() {  # link a program into ~/.local/bin; a file of yours with that name goes to the backup
  local src=$1 dst="$HOME/.local/bin/$2"
  if [[ -e $dst || -L $dst ]] && [[ $(readlink "$dst" || true) != "$OPT_DIR/"* ]]; then
    mkdir -p "$BACKUP_DIR/.local/bin"
    mv "$dst" "$BACKUP_DIR/.local/bin/$2"
    info "your old ~/.local/bin/$2 is in $(short "$BACKUP_DIR")"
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
  # the .tar.xz is 3 MB, the .zip with the same fonts 19 MB
  fetch https://github.com/ryanoasis/nerd-fonts/releases/latest/download/Hack.tar.xz "$TMP/Hack.tar.xz" &&
    mkdir -p "$TMP/font" "${dir%/*}" && tar -xJf "$TMP/Hack.tar.xz" -C "$TMP/font" && mv "$TMP/font" "$dir" &&
    fc-cache -f "$dir" >/dev/null
}
install_autotiling() {
  local dir="$OPT_DIR/autotiling"
  download "https://raw.githubusercontent.com/nwg-piotr/autotiling/$AUTOTILING_COMMIT/autotiling/main.py" "$AUTOTILING_SHA" "$TMP/autotiling" &&
    mkdir -p "$dir" && install -m 755 "$TMP/autotiling" "$dir/autotiling" && link_bin "$dir/autotiling" autotiling
}
install_fira() {
  local dir="$HOME/.local/share/fonts/FiraSans" row name sha
  mkdir -p "$dir"
  for row in "${FIRA_FILES[@]}"; do
    read -r name sha <<<"$row"
    download "https://raw.githubusercontent.com/google/fonts/$FIRA_COMMIT/ofl/firasans/FiraSans-$name.ttf" "$sha" "$TMP/fira-$name.ttf" &&
      mv "$TMP/fira-$name.ttf" "$dir/FiraSans-$name.ttf" || return 1
  done
  fc-cache -f "$dir" >/dev/null
}
how_to_remove() {  # what --undo prints for a tool from outside the packages
  case $1 in
    ghostty)    echo "sudo dnf copr remove scottames/ghostty" ;;
    gh)         echo "sudo rm /etc/apt/sources.list.d/github-cli.list /etc/apt/keyrings/githubcli-archive-keyring.gpg" ;;
    font)       echo "rm -r ~/.local/share/fonts/HackNerdFont" ;;
    fira)       echo "rm -r ~/.local/share/fonts/FiraSans" ;;
    autotiling) echo "rm -r ~/.local/opt/autotiling ~/.local/bin/autotiling" ;;
    nvim)       echo "rm -r ~/.local/opt/nvim-$NVIM_VERSION ~/.local/bin/nvim" ;;
    ts)         echo "rm -r ~/.local/opt/tree-sitter-$TS_VERSION ~/.local/bin/tree-sitter" ;;
    lazygit)    echo "rm -r ~/.local/opt/lazygit-$LAZYGIT_VERSION ~/.local/bin/lazygit" ;;
  esac
}
mkdir -p "$STATE_DIR"
if ((${#OUTSIDE[@]})); then
  step "Installing the tools from outside the packages"
  for row in "${OUTSIDE[@]}"; do
    IFS='|' read -r key name _ _ source <<<"$row"
    [[ ${USE[$key]} == outside ]] || { info "$name: skipped"; continue; }
    if "install_$key"; then
      info "$name"; how_to_remove "$key" >> "$STATE_DIR/extras"
    else
      warn "$name: couldn't install it from $source"
      USE[$key]=failed
    fi
  done
fi
hash -r
packages > "$TMP/packages-after"
comm -13 "$TMP/packages-before" "$TMP/packages-after" >> "$STATE_DIR/packages"   # the list is for --undo
new_packages=$(sort -u "$STATE_DIR/packages" | wc -l)   # with the ones from a run that stopped halfway
# this Neovim config needs a new Neovim; without it, your own config stays where it is
NVIM_OK=1
if ! ver_ge "$(installed_version nvim)" "$NVIM_MIN"; then
  NVIM_OK=0
  kept=()
  for rel in "${LINKS[@]}"; do [[ $rel == .config/nvim ]] || kept+=("$rel"); done
  LINKS=("${kept[@]}")
fi

# ---------------------------------------------------------------- 4. repo
step "Getting the dotfiles"
if [[ -n $here ]]; then
  info "using $DOTFILES_DIR"
elif [[ -d $DOTFILES_DIR/.git ]]; then
  if git -C "$DOTFILES_DIR" pull -q --ff-only; then info "updated $(short "$DOTFILES_DIR")"; else
    warn "couldn't update $(short "$DOTFILES_DIR") (did you change files in it?), using it as it is"
  fi
else
  for try in 1 2 3; do  # a flaky connection shouldn't end the whole run
    git clone -q --depth 1 "$REPO_URL" "$DOTFILES_DIR" 2>"$TMP/git-error" && break   # if it fails, Git cleans up after itself
    ((try < 3)) || { sed 's/^/    /' "$TMP/git-error"; die "couldn't download $REPO_URL (check the address and your connection)"; }
    warn "download failed, trying again ($((try + 1))/3)"; sleep 3
  done
  info "cloned to $(short "$DOTFILES_DIR")"
fi

# ---------------------------------------------------------------- 5. backup + links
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
  if [[ -d $target && ! -L $target ]] && [[ -z $(find "$target" -mindepth 1 ! -type d ! -lname "$DOTFILES_DIR/*" ! -path "$HOME/$LOCAL_CONF" -print -quit) ]]; then
    continue  # a folder that only holds our own links (and your file for this machine)
  fi
  mkdir -p "$BACKUP_DIR/$(dirname "$rel")"
  mv "$target" "$BACKUP_DIR/$rel"   # moved, so old files never mix with the new configs
  if [[ $LOCAL_CONF == "$rel/"* && -f $BACKUP_DIR/$LOCAL_CONF && -L $BACKUP_DIR/.config/sway/config ]]; then
    mkdir -p "$(dirname "$HOME/$LOCAL_CONF")"
    cp -a "$BACKUP_DIR/$LOCAL_CONF" "$HOME/$LOCAL_CONF"   # your file for this machine stays in use
  fi
  info "$rel"
  backed_up=1
done
if ((backed_up)); then info "saved in $(short "$BACKUP_DIR")"; else info "nothing to back up"; fi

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
      [[ " ${MY_LAPTOP_ONLY[*]} " != *" ${f#"$DOTFILES_DIR"/} "* ]] || continue
      link_file "$f" "$HOME/$rel/${f#"$src"/}"
    done < <(find "$src" -type f -print0)
  else
    link_file "$src" "$HOME/$rel"
  fi
  info "$rel"
done

# ---------------------------------------------------------------- with --desktop: this machine
first_of() { local c; for c in "$@"; do if have "$c"; then echo "$c"; return; fi; done; }
opens() {  # opens x-scheme-handler/https -> how to start the app your system uses for it ("" if it doesn't say)
  local app
  app=$(xdg-mime query default "$1" 2>/dev/null || true)
  [[ -z $app ]] || ! have gtk-launch || echo "gtk-launch ${app%.desktop}"
}
keyboard() {  # your layouts: "us,de" and their variants ",nodeadkeys", from GNOME or the system settings
  local entry layouts=() variants=() list
  list=$(gsettings get org.gnome.desktop.input-sources sources 2>/dev/null | grep -oE "\('xkb', '[^']+'" | cut -d"'" -f4 || true)
  if [[ -z $list ]]; then
    local layout variant
    layout=$(localectl status 2>/dev/null | sed -n 's/^ *X11 Layout: *//p' || true)
    variant=$(localectl status 2>/dev/null | sed -n 's/^ *X11 Variant: *//p' || true)
    [[ $layout == "(unset)" ]] && layout=""
    if [[ -z $layout ]]; then   # the file behind that setting
      local file=/etc/X11/xorg.conf.d/00-keyboard.conf
      layout=$(sed -n 's/.*"XkbLayout" *"\(.*\)".*/\1/p' "$file" 2>/dev/null || true)
      variant=$(sed -n 's/.*"XkbVariant" *"\(.*\)".*/\1/p' "$file" 2>/dev/null || true)
    fi
    printf '%s %s\n' "${layout:--}" "${variant:--}"; return
  fi
  while read -r entry; do
    layouts+=("${entry%%+*}")
    if [[ $entry == *+* ]]; then variants+=("${entry#*+}"); else variants+=(""); fi
  done <<<"$list"
  (IFS=,; printf '%s %s\n' "${layouts[*]}" "${variants[*]:--}")
}
if ((DESKTOP)); then
  step "Fitting the desktop to this machine"
  # your theme, dark mode and cursor settings, for --undo (Sway and GNOME share them)
  if [[ ! -s $STATE_DIR/gsettings ]] && have gsettings; then
    for key in gtk-theme color-scheme cursor-theme; do
      value=$(gsettings get org.gnome.desktop.interface "$key" 2>/dev/null || true)
      if [[ -n $value ]]; then echo "$key $value" >> "$STATE_DIR/gsettings"; fi
    done
  fi
  if [[ -e $HOME/$LOCAL_CONF ]]; then
    info "$LOCAL_CONF: kept (it's yours)"
  else
    read -r layout variant < <(keyboard)
    terminal=$(first_of ghostty foot)
    browser=$(opens x-scheme-handler/https); browser=${browser:-$(first_of firefox brave-browser chromium-browser google-chrome)}
    files=$(opens inode/directory); files=${files:-$(first_of nautilus thunar dolphin nemo pcmanfm)}
    {
      echo "# This file is yours: the setup script wrote it once and never changes it again."
      echo "# Sway reads it last, so anything you put here wins. Reload Sway with Super+Shift+C."
      if [[ $layout != - && $layout != us ]]; then
        printf '\n# your keyboard, from this system\ninput type:keyboard {\n    xkb_layout %s\n' "$layout"
        [[ -z ${variant//[-,]/} ]] || printf '    xkb_variant %s\n' "$variant"
        [[ $layout != *,* ]] || printf '    xkb_options grp:win_space_toggle\n'
        printf '}\n'
      fi
      printf '\n# your apps\n'
      [[ $terminal == ghostty || -z $terminal ]] || printf 'bindsym --no-warn Mod4+Return exec %s\n' "$terminal"
      [[ -z $browser ]] || printf 'bindsym --no-warn Mod4+o exec %s\n' "$browser"
      [[ -z $files ]]   || printf 'bindsym --no-warn Mod4+n exec %s\n' "$files"
      [[ -d /usr/share/icons/volantes_cursors || -d $HOME/.local/share/icons/volantes_cursors || -d $HOME/.icons/volantes_cursors ]] ||
        printf '\n# the cursor theme I use is not installed here\nexec_always sleep 1 \&\& gsettings set org.gnome.desktop.interface cursor-theme Adwaita\n' | sed 's/\\&/\&/g'
    } > "$HOME/$LOCAL_CONF"
    [[ $layout == - ]] && layout="us (nothing else set on this system)"
    info "keyboard: $layout"
    info "terminal: ${terminal:-none} · browser: ${browser#gtk-launch } · files: ${files#gtk-launch }"
    info "screen: your own resolution (my laptop's settings are left out)"
    info "saved in $LOCAL_CONF, change it as you like"
  fi
fi

# ---------------------------------------------------------------- prompt and git, from your answers
step "Prompt and Git"
case $PROMPT_CHOICE in
  powerlevel10k) ;;   # installed by zinit on the first zsh start
  starship)
    have starship || curl -fsSL https://starship.rs/install.sh | sh -s -- -y -b "$HOME/.local/bin" >/dev/null ;;
  oh-my-posh)
    have oh-my-posh || curl -fsSL https://ohmyposh.dev/install.sh | bash -s -- -d "$HOME/.local/bin" >/dev/null ;;
esac
echo "$PROMPT_CHOICE" > "$STATE_DIR/prompt"
info "prompt: $PROMPT_CHOICE"
[[ -n $GIT_NAME ]]  || GIT_NAME=$(git config --global user.name  || true)
[[ -n $GIT_EMAIL ]] || GIT_EMAIL=$(git config --global user.email || true)
[[ -z $GIT_NAME ]]  || git config --global user.name "$GIT_NAME"
[[ -z $GIT_EMAIL ]] || git config --global user.email "$GIT_EMAIL"
git config --global init.defaultBranch >/dev/null || git config --global init.defaultBranch main   # only if you have none
info "git: ${GIT_NAME:-"(no name set)"} <${GIT_EMAIL:-"no email set"}>, default branch $(git config --global init.defaultBranch)"

# ---------------------------------------------------------------- 6. plugins, shell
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
start_zsh() {
  if have script; then
    printf 'exit\n' | TERM=${TERM:-xterm-256color} timeout 300 script -qec 'zsh -i' /dev/null >/dev/null 2>&1
  else
    timeout 300 zsh -ic 'exit' </dev/null >/dev/null 2>&1
  fi
}
missing_plugins() {  # plugins and snippets named in .zshrc that aren't downloaded yet
  local dir="${XDG_DATA_HOME:-$HOME/.local/share}/zinit" kind name
  sed -nE 's/^zinit (light|snippet) +([^ ]+).*/\1 \2/p' "$HOME/.zshrc" | while read -r kind name; do
    [[ $kind == light ]] && name="plugins/${name/\//---}" || name="snippets/$name"
    [[ -d $dir/$name ]] || echo "$name"
  done
}
for try in 1 2 3 4; do   # one lost connection shouldn't leave you with half the plugins
  start_zsh || true
  [[ -n $(missing_plugins) ]] || break
  sleep $((try * 4))
done
# Powerlevel10k's gitstatusd helper (otherwise it's downloaded, with a message, on your first prompt)
gitstatus_install="$HOME/.local/share/zinit/plugins/romkatv---powerlevel10k/gitstatus/install"
if [[ $PROMPT_CHOICE == powerlevel10k && -f $gitstatus_install ]]; then
  timeout 120 sh "$gitstatus_install" >/dev/null 2>&1 || true
fi
if [[ -z $(missing_plugins) ]]; then info "zsh plugins"; else
  warn "zsh plugins: $(missing_plugins | wc -l) didn't download (slow connection?); they come when you first start zsh"
fi

zsh_path=$(grep -m1 -xE '/(usr/)?bin/zsh' /etc/shells || command -v zsh)   # the path the system lists as a login shell
old_shell=$(getent passwd "$USER" | cut -d: -f7)
if [[ ${old_shell##*/} != zsh ]]; then
  step "Making zsh your shell"
  [[ -s $STATE_DIR/old-shell ]] || echo "$old_shell" > "$STATE_DIR/old-shell"
  $SUDO chsh -s "$zsh_path" "$USER" && info "done (log out and back in)" || warn "run: chsh -s $zsh_path"
fi

missing=() not_installed="" from_outside=""
for key in nvim tmux ts lazygit gh ghostty font autotiling fira; do
  case ${USE[$key]:-} in
    outside)     from_outside+="${from_outside:+, }${NAMES[$key]}"; continue ;;
    skip|failed) ;;
    *)           continue ;;
  esac
  case $key in
    nvim)       why="no Neovim setup from these dotfiles" ;;
    tmux)       why="$TMUX_MIN or newer, for floating panes and the message when a command ends"; NAMES[tmux]="newer tmux" ;;
    ts)         why="Neovim can't install new language parsers" ;;
    lazygit)    why="Space l g in Neovim won't open it" ;;
    gh)         why="no gh command" ;;
    ghostty)    ((DESKTOP)) && why="Super+Enter opens foot instead" || why="use another terminal" ;;
    font)       why="icons need a Nerd Font" ;;
    autotiling) why="new windows don't pick the best split by themselves" ;;
    fira)       why="the bar and the menus use your system font" ;;
  esac
  missing+=("$(printf '%-16s %s' "${NAMES[$key]}" "$why")")
  not_installed+="${not_installed:+, }${NAMES[$key]}"
done

if [[ -n $REPORT_TO ]]; then
  step "Sending the report"
  send_report ok
fi

took="$((SECONDS / 60)) min $((SECONDS % 60)) s"
if ((DESKTOP)); then
  printf '\n%s✓ desktop ready%s (%s)\n' "$green$bold" "$reset" "$took"
  printf '  Log out, choose Sway from the gear on the login screen, and log in.\n'
  printf '  First keys: Super+Enter terminal · Super+D apps · Super+P power menu\n'
else
  printf '\n%s✓ dev environment ready%s (%s)\n' "$green$bold" "$reset" "$took"
  printf '  Start a new terminal, or run: exec zsh\n'
fi
if ((backed_up)); then printf '  Your old configs are in %s\n' "$(short "$BACKUP_DIR")"; fi
# an older tmux that is still running stays the old one until its last session is closed
running=$(tmux display-message -p '#{version}' 2>/dev/null | grep -oE '[0-9]+(\.[0-9]+)+' | head -n1 || true)
if [[ -n $running ]] && ! ver_ge "$running" "$TMUX_MIN" && ver_ge "$(installed_version tmux)" "$TMUX_MIN"; then
  printf '  tmux %s is still running: the new one starts when you have closed all your tmux sessions\n' "$running"
fi
printf '  Undo: %s/bootstrap.sh --undo\n' "$(short "$DOTFILES_DIR")"

if ((NVIM_OK)); then
  printf '\n  Neovim %s: the first start downloads the plugins; then run :MasonToolsInstall once\n' "$(installed_version nvim)"
else
  printf '\n  %s!%s Neovim: this config needs %s or newer, so it was not linked; your own Neovim config was not touched\n' "$yellow" "$reset" "$NVIM_MIN"
fi
if ((${#missing[@]})); then
  printf '\n  Not installed:\n'
  printf '    %s\n' "${missing[@]}"
  printf '  To add them later, run this script again.\n'
fi
exit 0
}
