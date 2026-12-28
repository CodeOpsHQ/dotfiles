# One command opens this project:  tmuxifier load-window app
# Your own: copy this file to <name>.window.sh, change the folder and the commands, then load-window <name>
window_root "~/app"
new_window "app"
run_cmd "nvim"
split_h 35
run_cmd "cargo run"
split_v 50
select_pane 1
