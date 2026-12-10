#!/usr/bin/env bash
# SPDX-License-Identifier: GPL-3.0-or-later
# Maintainer tool: build the live module for each supported GRUB release.
# Users install the bundled modules and need no compiler.
#
#   bash grub/live/build.sh /path/to/grub-2.12 /path/to/grub-2.14 /tmp/bsd-build
#
# Each argument is an unpacked official GNU GRUB source release. The module
# is compiled with GRUB's own module flags and checked by its module verifier.
set -Eeuo pipefail
SOURCE=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)
BUILD=$(mkdir -p -- "${3:?Usage: build.sh GRUB_2.12_SOURCE GRUB_2.14_SOURCE BUILD_DIRECTORY}" && cd -- "$3" && pwd)
for GRUB_SOURCE in "$1" "$2"; do
    GRUB_SOURCE=$(realpath -- "$GRUB_SOURCE")
    VERSION=$(sed -n 's/^AC_INIT(\[GRUB\],\[\([0-9.]*\)\],.*/\1/p' "$GRUB_SOURCE/configure.ac")
    case $VERSION in 2.12|2.14) ;; *) echo "Unsupported GRUB source: $GRUB_SOURCE ($VERSION)" >&2; exit 1 ;; esac
    for TARGET in i386-pc x86_64-efi; do
        OUT="$BUILD/$VERSION-$TARGET"
        mkdir -p -- "$OUT" "$SOURCE/$VERSION/$TARGET"
        (
            cd -- "$OUT"
            if test ! -f Makefile; then
                "$GRUB_SOURCE/configure" --with-platform="${TARGET#*-}" --target="${TARGET%-*}" \
                    --disable-werror --disable-nls --disable-grub-mkfont \
                    --disable-grub-mount --disable-device-mapper --disable-libzfs >/dev/null
            fi
            rm -f grub-core/bsd_live.module grub-core/bsd_live.mod
            make -C grub-core -f Makefile -f "$SOURCE/module.mk" \
                BSD_SOURCE="$SOURCE/bsd_live.c" bsd_live.mod
        )
        cp -- "$OUT/grub-core/bsd_live.mod" "$SOURCE/$VERSION/$TARGET/"
    done
done
(cd -- "$SOURCE" && sha256sum 2.1*/*/bsd_live.mod > SHA256SUMS)
