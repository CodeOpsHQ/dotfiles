-- Ctrl + h/j/k/l also leaves Neovim, into the tmux pane next to it.
-- This is one half; the other half is the tmux plugin with the same name (~/.config/tmux/tmux.conf).
-- The keys are in config/keymaps.lua. Outside tmux they only move between splits.
return {
  'christoomey/vim-tmux-navigator',
  cmd = { 'TmuxNavigateLeft', 'TmuxNavigateDown', 'TmuxNavigateUp', 'TmuxNavigateRight' },
  init = function()
    vim.g.tmux_navigator_no_mappings = 1
  end,
}
