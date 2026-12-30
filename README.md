# dotfiles
This repository contains my personal configuration files and scripts for optimizing my development environment. Includes settings for Bash, Vim, ZSH, and more. Easily back up, synchronize, and customize your environment.

## One command (Fedora and Ubuntu)

```bash
bash <(curl -fsSL https://raw.githubusercontent.com/CodeOpsHQ/dotfiles/main/bootstrap.sh)
```

Read [`bootstrap.sh`](bootstrap.sh) before you run it. It:

1. checks which tools your distro's packages can provide. If one is missing or too old, it shows you a list and **asks before it installs anything from outside them** (table below),
2. asks the rest, so you can walk away afterwards: your Git name and email (never stored in this repo), and which **prompt** you want. All three look exactly the same:
   - **Powerlevel10k** (my prompt; on [very limited support](https://github.com/romkatv/powerlevel10k): no new features, most bugs won't be fixed)
   - **Starship** (`.config/starship/starship.toml`)
   - **Oh My Posh** (`.config/oh-my-posh/p10k-pure.omp.toml`)
3. installs the tools with `dnf` (Fedora) or `apt` (Ubuntu): zsh, git, gh, neovim, tmux, fzf, zoxide, bat, ripgrep, fd, lazygit, podman, a C compiler, Node.js and the tree-sitter CLI (and Ghostty + the Hack Nerd Font on a desktop),
4. clones this repo to `~/dotfiles`, **backs up** every config it's about to replace to `~/.dotfiles-backup/<date>/` (nothing is deleted) and links the dev configs (zsh, nvim, tmux, ghostty, kitty, lazygit, yazi, the prompts),
5. installs the tmux and zsh plugins and makes zsh your shell.

Do you already have a `~/dotfiles` of your own? The script stops before it changes anything. Rename yours, or use another folder: put `DOTFILES_DIR=~/codeopshq-dotfiles` in front of the command.

It's safe to run again. Options: `--prompt powerlevel10k|starship|oh-my-posh`, `--name`, `--email`, `--yes` (no questions, and yes to the tools from outside the packages), `--no-gui`, `--desktop`, `--report` and `--undo` (all three below).

**From outside the packages, only if you say yes:**

| Tool | When | From |
|---|---|---|
| Neovim | your packages have a version older than 0.13 (every Ubuntu release today) | [neovim/neovim](https://github.com/neovim/neovim/releases) |
| tmux | older than 3.8 (every Ubuntu release today) | [tmux/tmux-builds](https://github.com/tmux/tmux-builds/releases), the tmux project's own builds |
| tree-sitter CLI | older than 0.26.1 | [tree-sitter/tree-sitter](https://github.com/tree-sitter/tree-sitter/releases) |
| LazyGit | not in your packages (Ubuntu 24.04) | [jesseduffield/lazygit](https://github.com/jesseduffield/lazygit/releases) |
| GitHub CLI | older than 2.47 (Ubuntu) | its official apt repo, [cli.github.com](https://cli.github.com) |
| Hack Nerd Font | on a desktop | [ryanoasis/nerd-fonts](https://github.com/ryanoasis/nerd-fonts/releases) |
| Ghostty | on a Fedora desktop | COPR `scottames/ghostty`, a community package |
| autotiling | with `--desktop` | [nwg-piotr/autotiling](https://github.com/nwg-piotr/autotiling) |
| Fira Sans | with `--desktop` | [google/fonts](https://github.com/google/fonts/tree/main/ofl/firasans) |

Neovim, tmux, tree-sitter and LazyGit are checked against their official checksums, autotiling and Fira Sans against checksums in the script. They go to `~/.local`, so your system's own versions stay as they are. Say no to Neovim and your current Neovim config isn't touched. Say no to tmux and everything still works, just without floating panes and the message below.

Switch prompts later: `echo starship > ~/.local/state/dotfiles/prompt` (or `powerlevel10k`, `oh-my-posh`), then open a new terminal.

## The terminal: Ghostty, Zsh and tmux

The tmux prefix is `Ctrl + Space`. The first four rows need tmux 3.8; in an older one, `*` opens a popup.

| Keys | What they do |
|---|---|
| prefix `*` | a floating terminal |
| prefix `W` | a small floating terminal in the top right corner, for tests or logs |
| prefix `;` / `z` / `@` | jump in and out / hide and show / float or normal split |
| prefix `Tab` / `Shift + Tab` | every window / every session, type to search |
| `Ctrl + h/j/k/l` | move through Neovim splits and tmux panes |
| prefix `Ctrl + l` | clear the screen |
| `Super` + `` ` `` (Sway) | Ghostty's quick terminal, from any app, also over a full-screen one. Needs Ghostty 1.4 or newer. If nothing happens, open Ghostty once |
| `Esc`, then `v` `v` | open the command you're typing in Neovim |

- **A message when a command is done:** if it took 10 seconds or more and you're not looking at it (you're in another tmux window or session, in another app, or you detached), you get a desktop message with the time and the exit code. It needs tmux 3.8 and `notify-send` (`libnotify`, on Ubuntu `libnotify-bin`). All three prompts send tmux the marks it needs.
- **One command opens a project:** `tmuxifier load-window app` runs [`~/.config/tmux/layouts/app.window.sh`](.config/tmux/layouts/app.window.sh). Copy that file for your own projects.
- **tmux 3.8:** Fedora and Arch have it. On Ubuntu the script above offers it; on other systems, `brew install tmux`.

## The whole desktop, too (Fedora)

```bash
bash <(curl -fsSL https://raw.githubusercontent.com/CodeOpsHQ/dotfiles/main/bootstrap.sh) --desktop
```

Everything above, plus **Sway**, **Waybar**, **Rofi**, notifications and a lock screen. Tested on Fedora 45. Your current desktop stays: at the login screen, click your name, then choose Sway from the gear.

My configs are written for my laptop, so the script fits them to yours: it copies your keyboard layout, finds your browser and file manager, uses your own screen's resolution, and falls back to the foot terminal if you say no to Ghostty.

| First keys (Super is the Windows key) | |
|---|---|
| `Super+Enter` | terminal |
| `Super+D` | open an app |
| `Super+1` to `9`, with `Shift` | go to a workspace, send the window there |
| `Super+Shift+Q` | close the window |
| `Super+P` | lock, suspend, log out, shut down |
| `Super+Shift+C` | reload the config |

### Make it yours

- **Your own settings** go in `~/.config/sway/local.conf`. The script writes this file once and never changes it again, and Sway reads it last, so it wins over my settings and over Fedora's. For example:

  ```
  output * bg ~/Pictures/wallpaper.jpg fill
  bindsym --no-warn Mod4+o exec firefox
  ```

- **Menu colors:** `~/.config/rofi/launchers/shared/colors.rasi` has one line with the theme name. Change `tokyonight` to one of the 15 others in `~/.config/rofi/colors/`.
- **Bigger changes:** fork the repo and point the script at your copy: `DOTFILES_REPO=https://github.com/YOU/dotfiles.git bash <(curl -fsSL …) --desktop`

### An email when it's done

Off by default. With `--report you@example.com`, the script emails you when it's done (your first keys, where your old configs are, how to undo it) or when it stopped (the step and the reason). It goes through **your own** [Brevo](https://www.brevo.com) account, so nobody else sees it.

1. Make your Brevo account first: new ones are checked before they can send. Then verify a sender there, on a domain you own.
2. Create an API key. You can restrict it to transactional email.
3. Add `--report you@example.com --report-from sender@your-domain.com` to the command. The script asks for the key, hides it, checks it with a test that sends nothing, and never saves it. For a run without questions, put it in `$BREVO_API_KEY`.

**The same thing in your own scripts.** For example, a backup that tells you when it fails. It needs `jq`, and `MAIL_FROM`, `MAIL_TO` and `BREVO_API_KEY` in the environment:

```bash
#!/usr/bin/env bash
set -Eeuo pipefail
exec > backup.log 2>&1

email() {  # email "subject" file  -> the message
  jq -n --arg from "$MAIL_FROM" --arg to "$MAIL_TO" --arg subject "$1" --rawfile text "$2" \
    '{sender: {email: $from}, to: [{email: $to}], subject: $subject, textContent: $text}'
}
send() {  # sends it through Brevo; the key never shows in the process list
  curl -sS --fail-with-body https://api.brevo.com/v3/smtp/email \
    -H @<(printf 'api-key: %s' "$BREVO_API_KEY") -H 'content-type: application/json' --data-binary @-
}
trap 'email "Backup failed" backup.log | send' ERR

tar -czf /backup/documents.tar.gz Documents
```

## Undo

```bash
~/dotfiles/bootstrap.sh --undo
```

Takes these configs out, puts your newest backup back, and restores your old shell, theme and cursor settings. The programs stay installed; it prints the commands that remove them.

## Manual install with GNU Stow

You need Git, fzf, Stow and zsh.

```bash
git clone https://github.com/codeopshq/dotfiles.git
cd dotfiles
stow .
```

This links everything, including the desktop configs (Sway, Waybar, Rofi).

The desktop configs also need: `sway`, `waybar`, `rofi` (the Wayland build; on older Ubuntu/Fedora it is the `rofi-wayland` package), `dunst`, `jq` (the notification center), `swaylock`, `swayidle`, Font Awesome 7 (Waybar and Rofi icons) and, optionally, `playerctl` (the power menu pauses media before suspend).

The Neovim config needs **Neovim 0.13 or newer** (check with `nvim --version`; Ubuntu's packages have an older one), a C compiler, the `tree-sitter` CLI (0.26.1 or newer), Node.js with npm, `git`, `ripgrep`, `curl`, `tar` and `unzip`. To try it next to your own config, without touching yours:

```bash
git clone https://github.com/CodeOpsHQ/dotfiles ~/codeops
ln -s ~/codeops/.config/nvim ~/.config/codeops
NVIM_APPNAME=codeops nvim   # then run :MasonToolsInstall once
```

## Contributing

If you have any suggestions or find any bugs, please open an issue or pull request on GitHub.

## License

This repository is released under the [MIT License](LICENSE).
