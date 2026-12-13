#!/bin/bash

######################################################################
#        ______          __     ____                 __  ______      #
#       / ____/___  ____/ /__  / __ \____  _____    / / / / __ \     #
#      / /   / __ \/ __  / _ \/ / / / __ \/ ___/   / /_/ / / / /     #
#     / /___/ /_/ / /_/ /  __/ /_/ / /_/ (__  )   / __  / /_/ /      #
#     \____/\____/\__,_/\___/\____/ .___/____/   /_/ /_/\___\_\      #
#                                /_/                                 #
######################################################################

# Set the path to the config and style files
config_file="${HOME}/.config/waybar/config"
config_background_file="${HOME}/.config/waybar/config-background"
style_file="${HOME}/.config/waybar/style.css"
style_background_file="${HOME}/.config/waybar/style-background.css"

# Swap names of config files
mv "${config_file}" "${config_file}.temp"
mv "${config_background_file}" "${config_file}"
mv "${config_file}.temp" "${config_background_file}"

# Swap names of style files
mv "${style_file}" "${style_file}.temp"
mv "${style_background_file}" "${style_file}"
mv "${style_file}.temp" "${style_background_file}"

echo "File names swapped successfully!"

# reload sway
# swaymsg reload

# pkill waybar && waybar &

# Ensure only one Waybar instance runs
pkill -x waybar && swaymsg reload

# reload sway
# swaymsg reload

# Ensure only one Waybar instance runs
# pkill -x waybar && sleep 0.1 && waybar &
