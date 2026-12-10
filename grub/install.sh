#!/usr/bin/env bash
# Blue Sea Dragon for GRUB: install, switch profile, or uninstall.
#
#   sudo ./grub/install.sh                 choose a profile interactively
#   sudo ./grub/install.sh 1080p           install the 1080p profile
#   sudo ./grub/install.sh 1080p --still   without the live pond
#   sudo ./grub/install.sh 1080p --live    the live pond on a GRUB it was not tested with
#   sudo ./grub/install.sh --uninstall     remove it and restore your GRUB
#
# It copies one theme profile into GRUB's theme directory, adds its settings
# as a separate, marked block, adds a menu script that turns the pond on,
# and regenerates grub.cfg only after the new one passes grub-script-check.
# It never runs grub-install and never touches menu entries, kernel
# arguments, disks or EFI variables.
set -Eeuo pipefail
umask 022

HERE=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)
NAME=blue-sea-dragon
STATE=/var/lib/$NAME-grub
SCRIPT=/etc/grub.d/99_$NAME
BEGIN="# BEGIN Blue Sea Dragon (managed by its install.sh; remove with --uninstall)"
END="# END Blue Sea Dragon"

say() { printf '%s\n' "$*"; }
die() { printf 'Blue Sea Dragon: %s\n' "$*" >&2; exit 1; }

usage() {
    sed -n '2,9s/^# \{0,1\}//p' "${BASH_SOURCE[0]}"
    exit "${1:-0}"
}

profile='' live=1 force_live=0 uninstall=0 timeout=''
while (($#)); do
    case $1 in
        720p|1080p|1440p) profile=$1 ;;
        --still) live=0 ;;
        --live) force_live=1 ;;
        --uninstall) uninstall=1 ;;
        --timeout) shift; [[ ${1:-} =~ ^[0-9]+$ ]] || die "--timeout needs seconds"; timeout=$1 ;;
        -h|--help) usage ;;
        *) printf 'Unknown option: %s\n\n' "$1" >&2; usage 2 ;;
    esac
    shift
done

((EUID == 0)) || die "run this with sudo: it changes GRUB's configuration."

# ------------------------------------------------------------ find GRUB
MKCONFIG='' GRUB_DIR='' CHECK=''
for candidate in grub-mkconfig grub2-mkconfig; do
    if command -v "$candidate" >/dev/null; then MKCONFIG=$(command -v "$candidate"); break; fi
done
for candidate in grub-script-check grub2-script-check; do
    if command -v "$candidate" >/dev/null; then CHECK=$(command -v "$candidate"); break; fi
done
for candidate in /boot/grub /boot/grub2; do
    if [[ -f $candidate/grub.cfg ]]; then GRUB_DIR=$candidate; break; fi
done
[[ $MKCONFIG ]] || die "grub-mkconfig was not found. Is this a GRUB system?"
[[ $CHECK ]] || die "grub-script-check was not found."
[[ $GRUB_DIR ]] || die "no grub.cfg in /boot/grub or /boot/grub2."
[[ -f /etc/default/grub ]] || die "/etc/default/grub was not found."

THEME_DIR=$GRUB_DIR/themes/$NAME
CFG=$GRUB_DIR/grub.cfg
# Debian and Ubuntu read /etc/default/grub.d after /etc/default/grub, and
# cloud images keep GRUB_TIMEOUT=0 there: settle last where it is read.
if grep -q 'default/grub.d' "$MKCONFIG" 2>/dev/null; then
    DEFAULTS=/etc/default/grub.d/99-$NAME.cfg
else
    DEFAULTS=/etc/default/grub
fi
VERSION=$("$MKCONFIG" --version 2>/dev/null | sed -n 's/.* \([0-9][0-9.]*\).*/\1/p' | head -n1)
case $VERSION in 2.12|2.12.*|2.14|2.14.*) MODULES=${VERSION:0:4} ;; *) MODULES='' ;; esac

# --------------------------------------------- transaction and rollback
WORK=$(mktemp -d)
mkdir -p -- "$WORK/saved"
committed=0
save() {  # remember a path's current state, once
    local key
    key=$(printf '%s' "$1" | tr / _)
    [[ -e $WORK/saved/$key.kind ]] && return
    if [[ -e $1 ]]; then
        cp -a -- "$1" "$WORK/saved/$key"
        echo present > "$WORK/saved/$key.kind"
    else
        echo absent > "$WORK/saved/$key.kind"
    fi
    printf '%s\n' "$1" >> "$WORK/saved/list"
}
restore() {
    local path key
    [[ -f $WORK/saved/list ]] || return 0
    while IFS= read -r path; do
        key=$(printf '%s' "$path" | tr / _)
        rm -rf -- "$path"
        if [[ $(cat "$WORK/saved/$key.kind") == present ]]; then cp -a -- "$WORK/saved/$key" "$path"; fi
    done < "$WORK/saved/list"
}
finish() {
    local status=$?
    if ((status != 0 && committed == 0)); then
        restore
        say "Nothing was changed: your previous GRUB configuration is still in place." >&2
    fi
    rm -rf -- "$WORK"
    rm -f -- "$CFG.$NAME-new"
    exit "$status"
}
trap finish EXIT

remove_block_to() {  # print a defaults file without our marked block
    awk -v begin="$BEGIN" -v end="$END" '
        $0 == begin { skip = 1; next }
        $0 == end && skip { skip = 0; next }
        !skip { print }' "$1"
}
remove_block() { remove_block_to "$1" > "$WORK/defaults" && cat "$WORK/defaults" > "$1"; }

regenerate() {
    "$MKCONFIG" -o "$CFG.$NAME-new" >"$WORK/mkconfig.log" 2>&1 \
        || { cat "$WORK/mkconfig.log" >&2; die "grub-mkconfig failed."; }
    "$CHECK" "$CFG.$NAME-new" || die "the new grub.cfg did not pass grub-script-check."
    mkdir -p -- "$STATE"
    cp -a -- "$CFG" "$STATE/grub.cfg.before"
    sync -f "$CFG.$NAME-new" 2>/dev/null || sync
    mv -f -- "$CFG.$NAME-new" "$CFG"
    committed=1
}

# ------------------------------------------------------------ uninstall
if ((uninstall)); then
    [[ -d $THEME_DIR || -f $SCRIPT || -f /etc/default/grub.d/99-$NAME.cfg ]] \
        || grep -qxF "$BEGIN" /etc/default/grub || die "Blue Sea Dragon is not installed."
    save "$THEME_DIR"; save "$SCRIPT"; save /etc/default/grub
    save "/etc/default/grub.d/99-$NAME.cfg"
    rm -rf -- "$THEME_DIR" "$SCRIPT" "/etc/default/grub.d/99-$NAME.cfg"
    grep -qxF "$BEGIN" /etc/default/grub && remove_block /etc/default/grub
    regenerate
    rm -rf -- "$STATE"
    say "Blue Sea Dragon was removed. GRUB's previous look returns at the next boot."
    exit 0
fi

# -------------------------------------------------------------- install
if [[ -z $profile && ! -t 0 ]]; then
    profile=1080p
    say "No profile was named; installing 1080p."
elif [[ -z $profile ]]; then
    say "Which display profile matches your screen?"
    select choice in "720p (1280x720)" "1080p (1920x1080)" "1440p (2560x1440 and larger)"; do
        [[ $choice ]] && { profile=${choice%% *}; break; }
    done
fi
[[ -f $HERE/themes/$profile/theme.txt ]] || die "profile $profile is missing from $HERE/themes."
case $profile in 720p) mode=1280x720 ;; 1080p) mode=1920x1080 ;; 1440p) mode=2560x1440 ;; esac

if ((live)) && [[ -z $MODULES ]]; then
    say "GRUB ${VERSION:-of an unknown version} is not one the live pond was built for (2.12, 2.14)."
    say "Installing the still theme instead."
    live=0
elif ((live && !force_live)) && [[ ! -f /etc/debian_version ]]; then
    # The modules are tested with Debian's and Ubuntu's GRUB. Other
    # distributions patch GRUB in their own ways, so it is their choice.
    say "The live pond is tested with Debian's and Ubuntu's GRUB. Installing the still theme."
    say "Add --live to try the pond; hold Shift while GRUB starts to skip it."
    live=0
fi
if ((live)); then
    (cd -- "$HERE/live" && sha256sum --quiet -c SHA256SUMS) || die "the live modules do not match SHA256SUMS."
fi

# What GRUB uses now, without our own settings from an earlier install.
remove_block_to /etc/default/grub > "$WORK/current"
dropins=/etc/default/grub.d
[[ $DEFAULTS == /etc/default/grub ]] && dropins=/nonexistent
current=$(env -i NAME="$NAME" CURRENT="$WORK/current" DROPINS="$dropins" bash -c '. "$CURRENT" >/dev/null 2>&1
    for f in "$DROPINS"/*.cfg; do
        [ -f "$f" ] && [ "$f" != "/etc/default/grub.d/99-$NAME.cfg" ] && . "$f" >/dev/null 2>&1
    done
    printf "%s|%s|%s|%s|%s" "${GRUB_TIMEOUT-}" "${GRUB_TIMEOUT_STYLE-}" \
        "${GRUB_TERMINAL-}" "${GRUB_TERMINAL_INPUT-}" "${GRUB_TERMINAL_OUTPUT-}"' 2>/dev/null || true)
IFS='|' read -r current_timeout current_style terminal terminal_input terminal_output <<< "$current"

# The menu has to be shown for a theme to be seen.
if [[ -z $timeout ]] && [[ $current_style == hidden || $current_style == countdown \
        || ! $current_timeout =~ ^[0-9]+$ || $current_timeout == 0 ]]; then
    if [[ $current_timeout =~ ^[1-9][0-9]*$ ]]; then timeout=$current_timeout; else timeout=5; fi
    say "Your GRUB menu is hidden, so the theme would never show. It will appear for $timeout seconds."
    say "Use --timeout SECONDS to choose another wait."
fi

# The theme needs gfxterm. Keep any other output, such as a serial console.
# GRUB_TERMINAL sets input and output together, so it is split to change one.
outputs=gfxterm
for word in ${terminal_output:-$terminal}; do
    case $word in console|gfxterm|vga_text|ofconsole|morse) ;; *) outputs+=" $word" ;; esac
done

save "$THEME_DIR"; save "$SCRIPT"; save "$DEFAULTS"
[[ $DEFAULTS == /etc/default/grub ]] || save /etc/default/grub

# The theme: one profile, plus the modules for this GRUB.
mkdir -p -- "$GRUB_DIR/themes"
rm -rf -- "$THEME_DIR" "$WORK/theme"
cp -r -- "$HERE/themes/$profile" "$WORK/theme"
if ((live)); then
    for target in i386-pc x86_64-efi; do
        mkdir -p -- "$WORK/theme/live/$target"
        cp -- "$HERE/live/$MODULES/$target/bsd_live.mod" "$WORK/theme/live/$target/"
    done
fi
((live)) || rm -rf -- "$WORK/theme/live"
cp -r -- "$WORK/theme" "$THEME_DIR"

# The settings, in a block of their own.
{
    printf '%s\n' "$BEGIN"
    printf 'GRUB_THEME="%s"\n' "$THEME_DIR/theme.txt"
    printf 'GRUB_GFXMODE="%s,auto"\n' "$mode"
    if [[ $terminal ]]; then
        printf 'GRUB_TERMINAL_INPUT="%s"\n' "${terminal_input:-$terminal}"
        printf 'unset GRUB_TERMINAL\n'
    fi
    printf 'GRUB_TERMINAL_OUTPUT="%s"\n' "$outputs"
    if [[ $timeout ]]; then
        printf 'GRUB_TIMEOUT_STYLE="menu"\n'
        printf 'GRUB_TIMEOUT="%s"\n' "$timeout"
    fi
    printf '%s\n' "$END"
} > "$WORK/block"
if [[ $DEFAULTS == /etc/default/grub ]]; then
    remove_block /etc/default/grub
    cat "$WORK/block" >> /etc/default/grub
else
    grep -qxF "$BEGIN" /etc/default/grub && remove_block /etc/default/grub
    mkdir -p -- /etc/default/grub.d
    cp -- "$WORK/block" "$DEFAULTS"
fi

# The menu script. It runs last, so another theme script cannot replace the
# pond's theme. Under Secure Boot lockdown GRUB refuses unsigned modules:
# the still theme is shown without trying. Holding Shift skips the pond.
cat > "$WORK/script" <<'SCRIPT'
#!/bin/sh
set -e
# Blue Sea Dragon for GRUB. Installed by its install.sh; remove with --uninstall.
prefix="/usr"
exec_prefix="/usr"
datarootdir="/usr/share"
for lib in /usr/share/grub/grub-mkconfig_lib /usr/share/grub2/grub-mkconfig_lib; do
    if [ -f "$lib" ]; then . "$lib"; break; fi
done
THEME_DIR="@THEME_DIR@"
[ -f "$THEME_DIR/theme.txt" ] || exit 0
dir=$(make_system_path_relative_to_its_root "$THEME_DIR")
probe=${grub_probe:-grub-probe}
if device=$($probe --target=device "$THEME_DIR/theme.txt" 2>/dev/null) \
        && $probe --device "$device" --target=fs >/dev/null 2>&1; then
    prepare_grub_to_access_device "$device"
else
    # grub-probe cannot name the disk: let GRUB find the theme at boot.
    echo "search --no-floppy --file --set=root $dir/theme.txt"
fi
cat <<EOF
insmod gfxmenu
insmod png
EOF
# 00_header loads the theme's fonts when GRUB_THEME is this theme and GRUB
# can read it. Otherwise, as when another script chose a different theme,
# they are loaded here.
if [ "${GRUB_THEME:-}" != "$THEME_DIR/theme.txt" ] \
        || ! is_path_readable_by_grub "$THEME_DIR/theme.txt" >/dev/null 2>&1; then
    for font in "$THEME_DIR"/*.pf2; do
        [ -f "$font" ] && echo "loadfont (\$root)$dir/$(basename "$font")"
    done
fi
cat <<EOF
set theme=(\$root)$dir/theme.txt
export theme
insmod keystatus
if keystatus --shift; then
  echo "Blue Sea Dragon: Shift is held, so the pond stays still."
elif [ "\$lockdown" != "y" -a -f (\$root)$dir/live/\${grub_cpu}-\${grub_platform}/bsd_live.mod ]; then
  if insmod (\$root)$dir/live/\${grub_cpu}-\${grub_platform}/bsd_live.mod; then
    bsd_live enable
  fi
fi
EOF
SCRIPT
sed "s|@THEME_DIR@|$THEME_DIR|" "$WORK/script" > "$SCRIPT"
chmod 755 "$SCRIPT"

regenerate
say "Blue Sea Dragon $profile is installed$( ((live)) && echo ", with the live pond for GRUB $MODULES")."
say "It appears at the next boot. Remove it with: sudo $HERE/install.sh --uninstall"
if ((live)); then
    say "With Secure Boot on, GRUB refuses unsigned modules and shows the still theme."
fi
