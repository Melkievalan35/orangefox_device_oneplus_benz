export FOX_MAINTAINER_PATCH_VERSION="1"
export FOX_BUILD_TYPE="Unofficial"
export OF_MAINTAINER="Melkievalan35"
export TARGET_DEVICE_ALT="benz,CPH2613,OP5D3FL1,CPH2613IN"
export FOX_TARGET_DEVICES="$TARGET_DEVICE_ALT"

export FOX_VIRTUAL_AB_DEVICE=1
export FOX_AB_DEVICE=1
export FOX_ENABLE_APP_MANAGER=1
export FOX_USE_BASH_SHELL=1
export FOX_ASH_IS_BASH=1
export FOX_USE_TAR_BINARY=1
export FOX_USE_SED_BINARY=1
export FOX_USE_XZ_UTILS=1
export FOX_USE_ZSTD_BINARY=1
export FOX_DELETE_AROMAFM=1
export OF_NO_TREBLE_COMPATIBILITY_CHECK=1
export OF_SKIP_MULTIUSER_FOLDERS_BACKUP=1
export OF_FLASHLIGHT_ENABLE=0
export OF_USE_GREEN_LED=0
export OF_STATUS_INDENT_LEFT=48
export OF_STATUS_INDENT_RIGHT=48
export OF_HIDE_NOTCH=1
export OF_CLOCK_POS=1
export OF_ALLOW_DISABLE_NAVBAR=0

# ---------------------------------------------------------------------------
# Build-tree fixes this device needs outside its own repo. Applied automatically
# when build/envsetup.sh sources this file; safe to run any number of times.
# ---------------------------------------------------------------------------
_benz_fixups() {
    local dir top patch ver f
    dir="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
    top="$(cd "$dir/../../.." && pwd)"

    # 1) OrangeFox foxstart.sh: keep the ROM's release (17) instead of the frozen
    #    vendor's (13); KeyMint needs it for /data decryption on OxygenOS 17.
    patch="$dir/patches/vendor_recovery-foxstart-prefer-rom-release.patch"
    if [ -f "$top/vendor/recovery/FoxExtras/sbin/foxstart.sh" ] && [ -f "$patch" ]; then
        if git -C "$top/vendor/recovery" apply --reverse --check "$patch" >/dev/null 2>&1; then
            :   # already applied
        elif git -C "$top/vendor/recovery" apply "$patch" >/dev/null 2>&1; then
            echo "benz: applied $(basename "$patch") to vendor/recovery"
        else
            echo "benz: WARNING: could not apply $(basename "$patch") to vendor/recovery; /data decryption will break" >&2
        fi
    fi

    # 2) Per-user temp folder for OrangeFox's packaging step (/tmp/fox-<uid> instead of
    #    /tmp/benz, /tmp/Fox_000_tmp, ...). On shared build servers those fixed paths can
    #    belong to another account; the build then reads its stale settings and no zip is made.
    for patch in "$dir/patches/vendor_recovery-per-user-tmp.patch:vendor/recovery" \
                 "$dir/patches/build_make-envsetup-per-user-tmp.patch:build/make"; do
        f="${patch##*:}"; patch="${patch%:*}"
        [ -f "$patch" ] && [ -d "$top/$f" ] || continue
        if git -C "$top/$f" apply --reverse --check "$patch" >/dev/null 2>&1; then
            :   # already applied
        elif git -C "$top/$f" apply "$patch" >/dev/null 2>&1; then
            echo "benz: applied $(basename "$patch") to $f"
            [ "$f" = "build/make" ] && echo "benz: run 'source build/envsetup.sh' once more so the change takes effect" >&2
        else
            echo "benz: WARNING: could not apply $(basename "$patch") to $f; the OrangeFox zip may not be made" >&2
        fi
    done

    # 3) CTS version lists must contain PLATFORM_VERSION from BoardConfig.mk,
    #    or the build stops with 'Could not find version ... in CTS platform release file'.
    ver="$(sed -n 's/^PLATFORM_VERSION[[:space:]]*:=[[:space:]]*//p' "$dir/BoardConfig.mk" | head -n 1)"
    if [ -n "$ver" ]; then
        for f in "$top/cts/tests/tests/os/assets/platform_releases.txt" \
                 "$top/cts/tests/tests/os/assets/platform_versions.txt"; do
            [ -f "$f" ] || continue
            grep -qx "$ver" "$f" && continue
            [ -n "$(tail -c 1 "$f")" ] && echo >> "$f"
            echo "$ver" >> "$f"
            echo "benz: added $ver to ${f#$top/}"
        done
    fi
}
_benz_fixups
unset -f _benz_fixups
