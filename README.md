# dotfiles
This repository contains my personal configuration files and scripts for optimizing my development environment. Includes settings for Bash, Vim, ZSH, and more. Easily back up, synchronize, and customize your environment.

## One command (Fedora and Ubuntu)

```bash
bash <(curl -fsSL https://raw.githubusercontent.com/CodeOpsHQ/dotfiles/main/bootstrap.sh)
```

Read [`bootstrap.sh`](bootstrap.sh) before you run it. It:

1. **backs up** every config it's about to replace to `~/.dotfiles-backup/<date>/` (nothing is deleted),
2. installs the tools with `dnf` (Fedora) or `apt` (Ubuntu): zsh, git, gh, neovim, tmux, fzf, zoxide, bat, ripgrep, fd, lazygit, podman (and Ghostty + the Hack Nerd Font on a desktop),
3. clones this repo to `~/dotfiles` and links the dev configs (zsh, nvim, tmux, ghostty, kitty, lazygit, yazi, the prompts),
4. asks which **prompt** you want. All three look exactly the same:
   - **Powerlevel10k** (my prompt; on [very limited support](https://github.com/romkatv/powerlevel10k): no new features, most bugs won't be fixed)
   - **Starship** (`.config/starship/starship.toml`)
   - **Oh My Posh** (`.config/oh-my-posh/p10k-pure.omp.toml`)
5. asks for your Git name and email (never stored in this repo),
6. installs the tmux and zsh plugins and makes zsh your shell.

It's safe to run again. Options: `--prompt powerlevel10k|starship|oh-my-posh`, `--name`, `--email`, `--yes` (no questions), `--no-gui`.

Switch prompts later: `echo starship > ~/.local/state/dotfiles/prompt` (or `powerlevel10k`, `oh-my-posh`), then open a new terminal.

## Manual install with GNU Stow

You need Git, fzf, Stow and zsh.

```bash
git clone https://github.com/codeopshq/dotfiles.git
cd dotfiles
stow .
```

This links everything, including the desktop configs (Sway, Waybar, Rofi).

The desktop configs also need: `sway`, `waybar`, `rofi` (the Wayland build; on older Ubuntu/Fedora it is the `rofi-wayland` package), `dunst`, `jq` (the notification center), `swaylock`, `swayidle`, Font Awesome 7 (Waybar and Rofi icons) and, optionally, `playerctl` (the power menu pauses media before suspend).

The Neovim config needs **Neovim 0.13 or newer** (check with `nvim --version`; some Ubuntu releases ship an older one), a C compiler, the `tree-sitter` CLI, Node.js, `curl` and `tar`. To try it next to your own config, without touching yours:

```bash
git clone https://github.com/CodeOpsHQ/dotfiles ~/codeops
ln -s ~/codeops/.config/nvim ~/.config/codeops
NVIM_APPNAME=codeops nvim   # then run :MasonToolsInstall once
```

## Contributing

If you have any suggestions or find any bugs, please open an issue or pull request on GitHub.

## License

This repository is released under the [MIT License](LICENSE).
