#!/usr/bin/env bash

######################################################################
#        ______          __     ____                 __  ______      #
#       / ____/___  ____/ /__  / __ \____  _____    / / / / __ \     #
#      / /   / __ \/ __  / _ \/ / / / __ \/ ___/   / /_/ / / / /     #
#     / /___/ /_/ / /_/ /  __/ /_/ / /_/ (__  )   / __  / /_/ /      #
#     \____/\____/\__,_/\___/\____/ .___/____/   /_/ /_/\___\_\      #
#                                /_/                                 #
######################################################################

# Rofi power menu: lock, suspend, log out, reboot, shut down.
# Same look as the launcher and the notification center (powermenu/menu.rasi).
#
#   powermenu.sh      open the menu (Waybar power button, $powermenu in Sway)
#
# Arrow keys or the mouse to pick; every action except Lock asks to confirm.

theme="$HOME/.config/rofi/powermenu/menu.rasi"
SEP=$'\x1e'                 # row separator, lets a card hold an icon line + a label line

# Icon (Nerd Font / Font Awesome glyph) and label per action, in menu order.
actions=(lock suspend logout reboot shutdown)
icons=($'' $'' $'' $'' $'')   # lock, moon, sign-out, refresh, power-off
labels=("Lock" "Suspend" "Log out" "Reboot" "Shut down")

card() {   # card <icon> <label> [icon size]
    printf "<span font='Hack Nerd Font Mono %s'>%s</span>\n<span size='small'>%s</span>" "${3:-28}" "$1" "$2"
}

# menu <title> <columns> <width> <row height> <extra theme> <cards...>
# prints the chosen index (empty on Escape)
menu() {
    local title="$1" cols="$2" width="$3" eh="$4" extra="$5"; shift 5
    local up; up=$(uptime -p | sed 's/^up //')
    printf '%s' "$@" | rofi -dmenu \
        -theme "$theme" \
        -theme-str "textbox-title { content: \"$title\"; }"$'\n'"textbox-uptime { content: \"  $up\"; }"$'\n'"listview { columns: $cols; }"$'\n'"window { width: ${width}px; }"$'\n'"$extra" \
        -sep "$SEP" -eh "$eh" -markup-rows -format i -no-custom -p ""
}

confirm() {   # confirm <label>  -> success only on "Yes"
    local choice
    # smaller than the power menu: narrow panel, small cards, no uptime
    local small="header { children: [ \"textbox-title\" ]; }"$'\n'"textbox-title { font: \"Fira Sans Bold 12\"; }"
    small+=$'\n'"mainbox { padding: 10px; spacing: 8px; }"$'\n'"listview { padding: 6px; spacing: 6px; }"
    small+=$'\n'"element { padding: 4px 4px 2px 4px; }"
    choice=$(menu "$1?" 2 180 3 "$small" "$(card $'' "Yes" 13)$SEP" "$(card $'' "No" 13)$SEP")
    [[ "$choice" == "0" ]]
}

lock() {
    if [[ -n "$SWAYSOCK" ]] && command -v swaylock >/dev/null; then
        swaylock -f                     # themed by ~/.config/swaylock/config
    elif command -v betterlockscreen >/dev/null; then
        betterlockscreen -l
    elif command -v i3lock >/dev/null; then
        i3lock
    fi
}

logout() {
    if [[ -n "$SWAYSOCK" ]]; then       # $DESKTOP_SESSION is often empty when Sway starts from a TTY
        swaymsg exit
    elif [[ "$DESKTOP_SESSION" == 'i3' ]]; then
        i3-msg exit
    elif [[ "$DESKTOP_SESSION" == 'bspwm' ]]; then
        bspc quit
    elif [[ "$DESKTOP_SESSION" == 'openbox' ]]; then
        openbox --exit
    elif [[ "$DESKTOP_SESSION" == 'plasma' ]]; then
        qdbus org.kde.ksmserver /KSMServer logout 0 0 0
    fi
}

# Toggle: the key again closes an open rofi.
if pgrep -x rofi >/dev/null; then
    pkill -x rofi
    exit 0
fi

rows=()
for i in "${!actions[@]}"; do
    rows+=("$(card "${icons[$i]}" "${labels[$i]}")$SEP")
done
choice=$(menu "Power" 5 640 4 "" "${rows[@]}")
[[ "$choice" =~ ^[0-9]+$ ]] || exit 0
action=${actions[$choice]}

case "$action" in
    lock)     lock ;;
    suspend)  confirm "Suspend"   && { command -v playerctl >/dev/null && playerctl --all-players pause; systemctl suspend; } ;;  # swayidle locks before sleep
    logout)   confirm "Log out"   && logout ;;
    reboot)   confirm "Reboot"    && systemctl reboot ;;
    shutdown) confirm "Shut down" && systemctl poweroff ;;
esac
