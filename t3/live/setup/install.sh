#!/bin/sh
set -eu

here=$(CDPATH= cd -P "$(dirname "$0")" && pwd)

find_t3() {
    if [ -n "${1:-}" ]; then
        printf '%s\n' "$1"
        return
    fi

    case "$(uname -s)" in
        Darwin)
            for base in /Applications "$HOME/Applications"; do
                for product in "T3 Code (Beta)" "T3 Code"; do
                    for name in "$product" "T3 Code" t3code; do
                        candidate="$base/$product.app/Contents/MacOS/$name"
                        if [ -x "$candidate" ]; then
                            printf '%s\n' "$candidate"
                            return
                        fi
                    done
                done
            done
            ;;
        Linux)
            for candidate in "$HOME/.local/opt/t3code/t3code" "$HOME/.local/bin/t3code" \
                "/opt/T3 Code (Beta)/t3code" "/opt/T3 Code/t3code" /opt/t3code/t3code \
                /usr/bin/t3code "/usr/local/bin/t3code" "$HOME/Applications/T3-Code-$(uname -m).AppImage"; do
                if [ -x "$candidate" ]; then
                    printf '%s\n' "$candidate"
                    return
                fi
            done
            ;;
    esac
}

app=$(find_t3 "$@")
status=0
if [ ! -f "$app" ] || [ ! -x "$app" ]; then
    echo "Could not locate T3 Code. Pass the full path of the desktop executable as the first argument." >&2
    status=1
else
    ELECTRON_RUN_AS_NODE=1 "$app" "$here/data/setup.cjs" || status=$?
fi

if [ -t 0 ]; then
    printf '\nPress Return to close. '
    read -r reply || true
elif [ -n "${DISPLAY:-}${WAYLAND_DISPLAY:-}" ] && command -v notify-send >/dev/null; then
    if [ "$status" -eq 0 ]; then
        notify-send "Blue Sea Dragon is ready" "In T3 Code, choose View > Use Custom Frontend and browse to the version folder inside ~/Blue Sea Dragon." || true
    else
        notify-send "Blue Sea Dragon setup stopped" "Run Linux.sh in a terminal for details." || true
    fi
fi
exit "$status"
