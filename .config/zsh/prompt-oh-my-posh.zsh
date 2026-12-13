######################################################################
#        ______          __     ____                 __  ______      #
#       / ____/___  ____/ /__  / __ \____  _____    / / / / __ \     #
#      / /   / __ \/ __  / _ \/ / / / __ \/ ___/   / /_/ / / / /     #
#     / /___/ /_/ / /_/ /  __/ /_/ / /_/ (__  )   / __  / /_/ /      #
#     \____/\____/\__,_/\___/\____/ .___/____/   /_/ /_/\___\_\      #
#                                /_/                                 #
######################################################################

# Oh My Posh prompt, styled exactly like the Powerlevel10k "Pure" setup (~/.p10k.zsh).
# The theme (transient prompt, blank line, colors) is in ~/.config/oh-my-posh/p10k-pure.omp.toml.
eval "$(oh-my-posh init zsh --config "${XDG_CONFIG_HOME:-$HOME/.config}/oh-my-posh/p10k-pure.omp.toml")"

# vi normal mode shows ❮ instead of ❯, like p10k (Oh My Posh doesn't know zsh's keymaps).
_dotfiles_omp_vimode() {
  case $KEYMAP in
    vicmd) PROMPT=${PROMPT//❯/❮} ;;
    *)     PROMPT=${PROMPT//❮/❯} ;;
  esac
  zle && zle .reset-prompt
}
autoload -Uz add-zle-hook-widget
add-zle-hook-widget keymap-select _dotfiles_omp_vimode
