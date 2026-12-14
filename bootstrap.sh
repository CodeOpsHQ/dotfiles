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
#   1. moves every config it's about to replace to   ~/.dotfiles-backup/<date>/
#   2. installs the tools with dnf (Fedora) or apt (Ubuntu)
#   3. clones this repo to ~/dotfiles (or updates it) and links the configs into place
#   4. asks which prompt you want: Powerlevel10k, Starship or Oh My Posh (all three look the same)
#   5. asks for your Git name and email (they're never stored in this repo)
#   6. installs the tmux and zsh plugins, makes zsh your shell
# Safe to run again: it skips what's already done.
#
# Options: --prompt powerlevel10k|starship|oh-my-posh   --name "Your Name"   --email you@example.com
#          --yes (no questions, use defaults)   --no-gui (skip Ghostty and the Nerd Font)
set -euo pipefail
USER=${USER:-$(id -un)}
# a stalled download (bad Wi-Fi, a slow mirror) gives up after 30 s instead of hanging forever
export GIT_HTTP_LOW_SPEED_LIMIT=1000 GIT_HTTP_LOW_SPEED_TIME=30

REPO_URL="${DOTFILES_REPO:-https://github.com/CodeOpsHQ/dotfiles.git}"
DOTFILES_DIR="${DOTFILES_DIR:-$HOME/dotfiles}"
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
  .config/ghostty
  .config/kitty
  .config/lazygit
  .config/yazi
)

PROMPT_CHOICE="" GIT_NAME="" GIT_EMAIL="" ASSUME_YES=0 GUI=auto
while (($#)); do
  case $1 in
    --prompt) PROMPT_CHOICE=$2; shift ;;
    --name)   GIT_NAME=$2; shift ;;
    --email)  GIT_EMAIL=$2; shift ;;
    --yes|-y) ASSUME_YES=1 ;;
    --no-gui) GUI=0 ;;
    -h|--help) sed -n '2,19p' "$0"; exit 0 ;;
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
quiet() {  # run a command silently; show its output only if it fails
  local log; log=$(mktemp)
  if "$@" >"$log" 2>&1; then rm -f "$log"; else local rc=$?; cat "$log" >&2; rm -f "$log"; return $rc; fi
}

# Questions read from the terminal, so this also works through `bash <(curl …)`.
ask() {  # ask "Question" default -> REPLY
  local q=$1 def=${2-}
  if ((ASSUME_YES)) || [[ ! -r /dev/tty ]]; then REPLY=$def; return; fi
  read -r -p "    $q${def:+ [$def]}: " REPLY </dev/tty || true
  REPLY=${REPLY:-$def}
}

if ((EUID == 0)); then SUDO=""; else
  have sudo || die "sudo is needed to install packages"
  SUDO="sudo"
fi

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

# ---------------------------------------------------------------- 1. backup
step "Backing up your current configs"
backed_up=0
for rel in "${LINKS[@]}"; do
  target="$HOME/$rel"
  [[ -e $target || -L $target ]] || continue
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

# ---------------------------------------------------------------- 2. packages
step "Installing packages ($DISTRO)"
if [[ $DISTRO == fedora ]]; then
  quiet $SUDO dnf install -y zsh git gh neovim tmux fzf zoxide bat ripgrep fd-find lazygit podman \
    curl unzip tar findutils fontconfig util-linux util-linux-script
  $SUDO dnf install -y lsd >/dev/null 2>&1 || warn "lsd not available (ls aliases fall back to ls)"
  if ((GUI)); then
    quiet $SUDO dnf install -y dnf-plugins-core
    quiet $SUDO dnf copr enable -y scottames/ghostty && quiet $SUDO dnf install -y ghostty \
      || warn "Ghostty not installed (community COPR scottames/ghostty)"
  fi
else
  export DEBIAN_FRONTEND=noninteractive
  quiet $SUDO apt-get update
  # Try the full batch first, including lazygit (packaged since Ubuntu 25.04).
  # On 24.04-based distros — and their derivatives such as Linux Mint 22.x —
  # lazygit isn't published at all, and one unknown package would abort the
  # whole run (set -e). In that case retry without it and install lazygit from
  # the official upstream binary instead.
  if ! quiet $SUDO apt-get install -y zsh git neovim tmux fzf zoxide bat ripgrep fd-find lazygit podman \
    curl wget unzip tar ca-certificates fontconfig bsdutils; then
    quiet $SUDO apt-get install -y zsh git neovim tmux fzf zoxide bat ripgrep fd-find podman \
      curl wget unzip tar ca-certificates fontconfig bsdutils
    if ! have lazygit; then
      LG_VER=$(curl -fsSL https://api.github.com/repos/jesseduffield/lazygit/releases/latest | grep -Po '"tag_name": *"v\K[^"]*' || true)
      tmp=$(mktemp -d)
      if [[ -n $LG_VER ]] && curl -fsLo "$tmp/lazygit.tar.gz" \
          "https://github.com/jesseduffield/lazygit/releases/download/v${LG_VER}/lazygit_${LG_VER}_Linux_x86_64.tar.gz" \
          && tar xf "$tmp/lazygit.tar.gz" -C "$tmp" lazygit; then
        mkdir -p "$HOME/.local/bin" && mv "$tmp/lazygit" "$HOME/.local/bin/lazygit"
        info "lazygit v${LG_VER} -> ~/.local/bin (official binary)"
      else
        warn "lazygit not installed — install it later: https://github.com/jesseduffield/lazygit#ubuntu"
      fi
      rm -rf "$tmp"
    fi
  fi
  $SUDO apt-get install -y lsd >/dev/null 2>&1 || warn "lsd not available (ls aliases fall back to ls)"
  # gh: the Ubuntu archive's version is too old to work, so use GitHub's official apt repo
  if ! have gh || [[ $(gh --version | head -1) == *" 2.4"[0-6]* ]]; then
    $SUDO mkdir -p -m 755 /etc/apt/keyrings
    curl -fsSL https://cli.github.com/packages/githubcli-archive-keyring.gpg \
      | $SUDO tee /etc/apt/keyrings/githubcli-archive-keyring.gpg >/dev/null
    $SUDO chmod go+r /etc/apt/keyrings/githubcli-archive-keyring.gpg
    echo "deb [arch=$(dpkg --print-architecture) signed-by=/etc/apt/keyrings/githubcli-archive-keyring.gpg] https://cli.github.com/packages stable main" \
      | $SUDO tee /etc/apt/sources.list.d/github-cli.list >/dev/null
    quiet $SUDO apt-get update && quiet $SUDO apt-get install -y gh
  fi
  if ((GUI)); then
    $SUDO apt-get install -y ghostty >/dev/null 2>&1 || warn "Ghostty not installed (in the archive from Ubuntu 26.04)"
  fi
  # Ubuntu names these commands batcat and fdfind; give them their usual names
  mkdir -p "$HOME/.local/bin"
  have batcat && ln -sfn "$(command -v batcat)" "$HOME/.local/bin/bat"
  have fdfind && ln -sfn "$(command -v fdfind)" "$HOME/.local/bin/fd"
fi
mkdir -p "$HOME/.local/bin"
export PATH="$HOME/.local/bin:$PATH"
info "zsh, git, gh, neovim, tmux, fzf, zoxide, bat, ripgrep, fd, lazygit, podman"

# ---------------------------------------------------------------- 3. repo + links
step "Getting the dotfiles"
here=$(cd "$(dirname "${BASH_SOURCE[0]}")" 2>/dev/null && pwd || true)
if [[ -n $here && -f $here/bootstrap.sh && -d $here/.git ]]; then
  DOTFILES_DIR=$here
  info "using $DOTFILES_DIR"
elif [[ -d $DOTFILES_DIR/.git ]]; then
  git -C "$DOTFILES_DIR" pull -q --ff-only || warn "couldn't update $DOTFILES_DIR (local changes?), using it as is"
  info "updated ${DOTFILES_DIR/#$HOME/~}"
else
  for try in 1 2 3; do  # a flaky connection shouldn't end the whole run
    git clone -q --depth 1 "$REPO_URL" "$DOTFILES_DIR" && break
    rm -rf "$DOTFILES_DIR"
    (( try < 3 )) || die "couldn't download the dotfiles (check your connection and run this again)"
    warn "download failed, trying again ($((try + 1))/3)"; sleep 3
  done
  info "cloned to ${DOTFILES_DIR/#$HOME/~}"
fi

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
    [[ -L $HOME/$rel ]] && rm -f "$HOME/$rel"
    while IFS= read -r -d '' f; do
      link_file "$f" "$HOME/$rel/${f#"$src"/}"
    done < <(find "$src" -type f -print0)
  else
    link_file "$src" "$HOME/$rel"
  fi
  info "$rel"
done

# ---------------------------------------------------------------- 4. prompt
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
    info "  2) Starship       (actively maintained)"
    info "  3) Oh My Posh     (actively maintained)"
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

# ---------------------------------------------------------------- 5. git identity
step "Git"
[[ -n $GIT_NAME ]]  || GIT_NAME=$(git config --global user.name  || true)
[[ -n $GIT_EMAIL ]] || GIT_EMAIL=$(git config --global user.email || true)
[[ -n $GIT_NAME ]]  || { ask "Your name for Git commits" ""; GIT_NAME=$REPLY; }
[[ -n $GIT_EMAIL ]] || { ask "Your email for Git commits" ""; GIT_EMAIL=$REPLY; }
[[ -n $GIT_NAME ]]  && git config --global user.name "$GIT_NAME"
[[ -n $GIT_EMAIL ]] && git config --global user.email "$GIT_EMAIL"
git config --global init.defaultBranch main
info "${GIT_NAME:-"(no name set)"} <${GIT_EMAIL:-"no email set"}>, default branch main"

# ---------------------------------------------------------------- 6. plugins, font, shell
step "Plugins"
TPM="$HOME/.config/tmux/plugins/tpm"
[[ -d $TPM ]] || git clone -q --depth 1 https://github.com/tmux-plugins/tpm "$TPM"
if timeout 300 "$TPM/bin/install_plugins" >/dev/null 2>&1; then
  info "tmux plugins"
else
  warn "tmux plugins: some didn't install; press Ctrl-Space then I inside tmux to finish"
fi
# start zsh once (in a pseudo-terminal, up to its first prompt) so zinit downloads every plugin
# and the prompt now, instead of on your first login
if have script; then
  printf 'exit\n' | TERM=${TERM:-xterm-256color} timeout 300 script -qec 'zsh -i' /dev/null >/dev/null 2>&1 || true
else
  timeout 300 zsh -ic 'exit' </dev/null >/dev/null 2>&1 || true
fi
# Powerlevel10k's gitstatusd helper (otherwise it's downloaded, with a message, on your first prompt)
gitstatus_install="$HOME/.local/share/zinit/plugins/romkatv---powerlevel10k/gitstatus/install"
if [[ $PROMPT_CHOICE == powerlevel10k && -f $gitstatus_install ]]; then
  timeout 120 sh "$gitstatus_install" >/dev/null 2>&1 || true
fi
info "zsh plugins"

if ((GUI)); then
  font_dir="$HOME/.local/share/fonts/HackNerdFont"
  if [[ ! -d $font_dir ]]; then
    tmp=$(mktemp -d)
    curl -fsSL -o "$tmp/Hack.zip" https://github.com/ryanoasis/nerd-fonts/releases/latest/download/Hack.zip \
      && mkdir -p "$font_dir" && unzip -q -o "$tmp/Hack.zip" -d "$font_dir" && fc-cache -f "$font_dir" >/dev/null \
      && info "Hack Nerd Font" || warn "couldn't install the Hack Nerd Font"
    rm -rf "$tmp"
  fi
fi

zsh_path=$(command -v zsh)
if [[ $(getent passwd "$USER" | cut -d: -f7) != "$zsh_path" ]]; then
  step "Making zsh your shell"
  $SUDO chsh -s "$zsh_path" "$USER" && info "done (log out and back in)" || warn "run: chsh -s $zsh_path"
fi

printf '\n%s✓ dev environment ready%s\n' "$green$bold" "$reset"
printf '  Start a new terminal, or run: exec zsh\n'
((backed_up)) && printf '  Your old configs are in %s\n' "${BACKUP_DIR/#$HOME/~}"
exit 0
