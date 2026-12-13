#!/usr/bin/env bash

######################################################################
#        ______          __     ____                 __  ______      #
#       / ____/___  ____/ /__  / __ \____  _____    / / / / __ \     #
#      / /   / __ \/ __  / _ \/ / / / __ \/ ___/   / /_/ / / / /     #
#     / /___/ /_/ / /_/ /  __/ /_/ / /_/ (__  )   / __  / /_/ /      #
#     \____/\____/\__,_/\___/\____/ .___/____/   /_/ /_/\___\_\      #
#                                /_/                                 #
######################################################################

# Rofi notification center for dunst.
#
#   notifications.sh            open the notification center
#   notifications.sh --waybar   print JSON status for the waybar module
#
# In the menu:
#   Enter / double-click   show the notification again as a popup
#   Alt+D                  delete the selected notification
#   Alt+N  or DND button   pause / resume popups (Do Not Disturb)
#   Alt+C  or Clear button delete every notification

theme="$HOME/.config/rofi/notifications/notifications.rasi"
waybar_signal=9

ICON_BELL=$''       # bell
ICON_BELL_OFF=$''   # bell-slash
ICON_TRASH=$''      # trash

SEP=$'\x1e'               # rofi row separator, lets a card span several lines

refresh_waybar() { pkill -RTMIN+"$waybar_signal" waybar 2>/dev/null; }

history_count() { dunstctl count history 2>/dev/null || echo 0; }

is_paused() { [[ "$(dunstctl is-paused 2>/dev/null)" == "true" ]]; }

# ---------------------------------------------------------------- waybar ---
if [[ "$1" == "--waybar" ]]; then
    count=$(history_count)
    if is_paused; then
        icon=$ICON_BELL_OFF; class="dnd"; tip="Do Not Disturb is on"
    elif (( count > 0 )); then
        icon=$ICON_BELL; class="unread"; tip="$count notification(s)"
    else
        icon=$ICON_BELL; class="empty"; tip="No notifications"
    fi
    text="$icon"
    (( count > 0 )) && text="$icon $count"
    tip="$tip\nLeft: open  ·  Right: Do Not Disturb  ·  Middle: clear all"
    printf '{"text":"%s","tooltip":"%s","class":"%s"}\n' "$text" "$tip" "$class"
    exit 0
fi

# Toggle: pressing the key again closes an open rofi.
if pgrep -x rofi >/dev/null; then
    pkill -x rofi
    exit 0
fi

# ------------------------------------------------------------------ menu ---
# Escape text for Pango markup.
esc() { sed -e 's/&/\&amp;/g' -e 's/</\&lt;/g' -e 's/>/\&gt;/g'; }

# Cut a string to N characters, adding "…" when shortened.
clip() {
    local s="$1" n="$2"
    (( ${#s} > n )) && s="${s:0:n-1}…"
    printf '%s' "$s"
}

# "now", "5m ago", "2h ago", "3d ago" from dunst's timestamp (µs since boot).
age() {
    local now secs
    now=$(cut -d' ' -f1 /proc/uptime | cut -d. -f1)
    secs=$(( now - $1 / 1000000 ))
    (( secs < 0 )) && secs=0
    if   (( secs < 60 ));    then echo "now"
    elif (( secs < 3600 ));  then echo "$(( secs / 60 ))m ago"
    elif (( secs < 86400 )); then echo "$(( secs / 3600 ))h ago"
    else                          echo "$(( secs / 86400 ))d ago"
    fi
}

selected_row=0

while true; do
    ids=()
    cards=()
    icons=()

    count=$(history_count)

    # Fields joined by \x1f (non-whitespace, so empty fields survive `read`).
    while IFS=$'\x1f' read -r id app summary body ts icon; do
        [[ -z "$id" ]] && continue
        summary=$(clip "$summary" 42 | esc)
        body=$(printf '%s' "$body" | sed 's/<[^>]*>//g' | tr -s ' ')
        body=$(clip "$body" 60 | esc)
        meta=$(printf '%s · %s' "$app" "$(age "$ts")" | esc)

        card="<b>$summary</b>"
        [[ -n "${body// }" ]] && card+=$'\n'"<span size='small'>$body</span>"
        card+=$'\n'"<span size='x-small' alpha='55%'>$meta</span>"

        ids+=("$id")
        cards+=("$card")
        icons+=("${icon:-dialog-information}")
    done < <(dunstctl history | jq -r '
        .data[0] | sort_by(-.timestamp.data)[] |
        [ .id.data, .appname.data, .summary.data,
          (.body.data | gsub("[\n\t]"; " ")), .timestamp.data, .icon_path.data ]
        | map(tostring | gsub("[\u001e\u001f]"; " ")) | join("\u001f")')

    # Header state (layout and colors live in notifications.rasi).
    # Each block must go on its own line: rofi's parser reads a quoted
    # string up to the last quote on the line.
    if is_paused; then
        dnd_btn="button-dnd { content: \"$ICON_BELL_OFF  DND on\"; background-color: #F7768EFF; text-color: #15161EFF; }"
    else
        dnd_btn="button-dnd { content: \"$ICON_BELL  DND off\"; }"
    fi
    clear_btn="button-clear { content: \"$ICON_TRASH  Clear all\"; }"
    title="textbox-title { content: \"Notifications  <span size='small' alpha='55%'>$count</span>\"; markup: true; }"

    # -no-custom stops Enter on typed text, but with an empty list it makes
    # rofi exit immediately, so the empty state uses a message instead.
    extra_args=(-no-custom)
    empty_fix=""
    if (( count == 0 )); then
        extra_args=(-mesg "<span size='xx-large'>$ICON_BELL</span>
No notifications")
        # Rofi crashes (segfault) when a header button is clicked while the
        # list has no rows, so give it one invisible placeholder row.
        empty_fix="element normal.normal, element alternate.normal, element selected.normal { background-color: transparent; border: 0px; }"$'\n'"listview { border: 0px; }"
    fi

    choice=$({ if (( ${#cards[@]} == 0 )); then
                   printf '%s' "$SEP"                    # invisible placeholder
               fi
               for i in "${!cards[@]}"; do
                   printf '%s\0icon\x1f%s%s' "${cards[$i]}" "${icons[$i]}" "$SEP"
               done; } | rofi -dmenu \
        -theme "$theme" \
        -theme-str "$dnd_btn"$'\n'"$clear_btn"$'\n'"$title"$'\n'"$empty_fix" \
        -eh 3 \
        -p "" \
        "${extra_args[@]}" \
        -sep "$SEP" \
        -markup-rows \
        -show-icons \
        -format i \
        -selected-row "$selected_row" \
        -kb-custom-1 "Alt+d" \
        -kb-custom-2 "Alt+n" \
        -kb-custom-3 "Alt+c")
    rc=$?

    target=""
    if [[ "$choice" =~ ^[0-9]+$ ]] && (( choice < ${#ids[@]} )); then
        target="${ids[$choice]}"
        selected_row=$choice
    fi

    case "$rc" in
        0)  # Enter: show it again as a popup
            [[ -n "$target" ]] && dunstctl history-pop "$target"
            refresh_waybar
            break
            ;;
        10) # Alt+D: delete one, stay open
            [[ -n "$target" ]] && dunstctl history-rm "$target"
            refresh_waybar
            ;;
        11) # DND button / Alt+N: toggle, stay open
            dunstctl set-paused toggle
            refresh_waybar
            ;;
        12) # Clear button / Alt+C: clear all, stay open on the empty state
            dunstctl history-clear
            refresh_waybar
            selected_row=0
            ;;
        *)  # Escape / click outside
            break
            ;;
    esac
done
