# dotfiles
This repository contains my personal configuration files and scripts for optimizing my development environment. Includes settings for Bash, Vim, ZSH, and more. Easily back up, synchronize, and customize your environment.

## One command (Fedora and Ubuntu)

```bash
bash <(curl -fsSL https://raw.githubusercontent.com/CodeOpsHQ/dotfiles/main/bootstrap.sh)
```

Read [`bootstrap.sh`](bootstrap.sh) before you run it. It:

1. checks which tools your distro's packages can provide. If one is missing or too old, it shows you a list and **asks before it installs anything from outside them** (table below),
2. installs the tools with `dnf` (Fedora) or `apt` (Ubuntu): zsh, git, gh, neovim, tmux, fzf, zoxide, bat, ripgrep, fd, lazygit, podman, a C compiler, Node.js and the tree-sitter CLI (and Ghostty + the Hack Nerd Font on a desktop),
3. clones this repo to `~/dotfiles`, **backs up** every config it's about to replace to `~/.dotfiles-backup/<date>/` (nothing is deleted) and links the dev configs (zsh, nvim, tmux, ghostty, kitty, lazygit, yazi, the prompts),
4. asks which **prompt** you want. All three look exactly the same:
   - **Powerlevel10k** (my prompt; on [very limited support](https://github.com/romkatv/powerlevel10k): no new features, most bugs won't be fixed)
   - **Starship** (`.config/starship/starship.toml`)
   - **Oh My Posh** (`.config/oh-my-posh/p10k-pure.omp.toml`)
5. asks for your Git name and email (never stored in this repo),
6. installs the tmux and zsh plugins and makes zsh your shell.

It's safe to run again. Options: `--prompt powerlevel10k|starship|oh-my-posh`, `--name`, `--email`, `--yes` (no questions, and yes to the tools from outside the packages), `--no-gui`.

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

Neovim, tmux, tree-sitter and LazyGit are checked against their official checksums and go to `~/.local`, so your system's own versions stay as they are. Say no to Neovim and your current Neovim config isn't touched. Say no to tmux and everything still works, just without floating panes and the message below.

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
