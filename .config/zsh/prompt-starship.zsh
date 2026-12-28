######################################################################
#        ______          __     ____                 __  ______      #
#       / ____/___  ____/ /__  / __ \____  _____    / / / / __ \     #
#      / /   / __ \/ __  / _ \/ / / / __ \/ ___/   / /_/ / / / /     #
#     / /___/ /_/ / /_/ /  __/ /_/ / /_/ (__  )   / __  / /_/ /      #
#     \____/\____/\__,_/\___/\____/ .___/____/   /_/ /_/\___\_\      #
#                                /_/                                 #
######################################################################

# Starship prompt, styled exactly like the Powerlevel10k "Pure" setup (~/.p10k.zsh).
export STARSHIP_CONFIG="${STARSHIP_CONFIG:-$HOME/.config/starship/starship.toml}"
eval "$(starship init zsh)"

autoload -Uz add-zsh-hook add-zle-hook-widget
zmodload zsh/datetime

# Command duration in p10k's format ("6s", "1m 5s", "2h 0m 3s"), shown from 5 s.
# The invisible marks (OSC 133; C = start, D = end + exit code) are for the "done" message in tmux.conf.
_dotfiles_cmd_start() { _dotfiles_t0=$EPOCHREALTIME; print -n '\e]133;C\a'; }
_dotfiles_cmd_duration() {
  local code=$?
  unset DOTFILES_CMD_DURATION
  [[ -n $_dotfiles_t0 ]] || return
  print -n "\e]133;D;$code\a"
  local elapsed=$(( EPOCHREALTIME - _dotfiles_t0 )); unset _dotfiles_t0
  (( elapsed >= 5 )) || return
  local -i t=$(( elapsed + 0.5 )) d h m s
  (( d = t / 86400, h = t / 3600 % 24, m = t / 60 % 60, s = t % 60 ))
  local out=
  (( d )) && out+="${d}d "
  (( d || h )) && out+="${h}h "
  (( d || h || m )) && out+="${m}m "
  export DOTFILES_CMD_DURATION="${out}${s}s"
}
add-zsh-hook preexec _dotfiles_cmd_start
precmd_functions=(_dotfiles_cmd_duration $precmd_functions)

# Transient prompt (p10k TRANSIENT_PROMPT=always): after Enter, the old prompt becomes "❯ command".
_dotfiles_prompt=$PROMPT _dotfiles_rprompt=$RPROMPT
_dotfiles_transient() { PROMPT='%(?.%F{5}.%F{1})❯%f ' RPROMPT=''; zle .reset-prompt; }
# A blank line before each prompt except the first (p10k PROMPT_ADD_NEWLINE); it's part of
# the prompt, so the transient prompt removes it too.
_dotfiles_restore() {
  PROMPT=${_dotfiles_seen:+$'\n'}$_dotfiles_prompt RPROMPT=$_dotfiles_rprompt
  _dotfiles_seen=1
}
add-zle-hook-widget line-finish _dotfiles_transient
add-zsh-hook precmd _dotfiles_restore
