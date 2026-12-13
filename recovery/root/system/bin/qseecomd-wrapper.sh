#!/system/bin/sh
# Ensure libgpt.so (required by benz qseecomd GPT_INIT) is available in /vendor/lib64.
# If not baked into the ramdisk, temporarily mount stock vendor read-only from super
# and stage libgpt.so plus any missing direct/transitive dependencies.

LOGFILE="/tmp/recovery.log"
log_msg() {
    echo "I:qseecomd-wrapper: $1" >> "$LOGFILE" 2>/dev/null || true
    log -t qseecomd-wrapper "$1" 2>/dev/null || true
}

if [ ! -e /vendor/lib64/libgpt.so ]; then
    SLOT="$(getprop ro.boot.slot_suffix)"
    VDEV=""
    for _i in 1 2 3 4 5 6 7 8 9 10 11 12 13 14 15; do
        for cand in \
            "/dev/block/bootdevice/by-name/vendor" \
            "/dev/block/mapper/vendor${SLOT}" \
            "/dev/block/mapper/vendor"; do
            if [ -e "$cand" ]; then
                VDEV="$cand"
                break
            fi
        done
        [ -n "$VDEV" ] && break
        sleep 0.2
    done

    if [ -n "$VDEV" ]; then
        MNT="/tmp/vendor_qsee"
        mkdir -p "$MNT"
        if mount -t erofs -o ro "$VDEV" "$MNT" 2>/dev/null || mount -o ro "$VDEV" "$MNT" 2>/dev/null; then
            if [ -f "$MNT/etc/sec_config" ] && [ ! -e /vendor/etc/sec_config ]; then
                cp "$MNT/etc/sec_config" /vendor/etc/sec_config && chmod 0644 /vendor/etc/sec_config
                log_msg "Staged sec_config from $VDEV"
            fi
            if [ -f "$MNT/lib64/libgpt.so" ]; then
                cp "$MNT/lib64/libgpt.so" /vendor/lib64/libgpt.so && chmod 0644 /vendor/lib64/libgpt.so
                log_msg "Staged libgpt.so from $VDEV"
                if command -v readelf >/dev/null 2>&1; then
                    QUEUE="libgpt.so"
                    SEEN=""
                    while [ -n "$QUEUE" ]; do
                        CUR="${QUEUE%% *}"
                        if [ "$CUR" = "$QUEUE" ]; then QUEUE=""; else QUEUE="${QUEUE#* }"; fi
                        case " $SEEN " in *" $CUR "*) continue ;; esac
                        SEEN="$SEEN $CUR"
                        TARGET=""
                        [ -f "/vendor/lib64/$CUR" ] && TARGET="/vendor/lib64/$CUR"
                        [ -z "$TARGET" ] && [ -f "$MNT/lib64/$CUR" ] && TARGET="$MNT/lib64/$CUR"
                        [ -z "$TARGET" ] && continue
                        for dep in $(readelf -d "$TARGET" 2>/dev/null | sed -n 's/.*Shared library: \[\([^]]*\)\].*/\1/p'); do
                            if [ ! -e "/vendor/lib64/$dep" ] && [ ! -e "/vendor/lib64/hw/$dep" ] && [ ! -e "/system/lib64/$dep" ] && [ -f "$MNT/lib64/$dep" ]; then
                                cp "$MNT/lib64/$dep" "/vendor/lib64/$dep" && chmod 0644 "/vendor/lib64/$dep"
                                log_msg "Staged missing dependency $dep from $VDEV"
                                QUEUE="$QUEUE $dep"
                            fi
                        done
                    done
                fi
            else
                log_msg "libgpt.so not found in $MNT/lib64"
            fi
            umount "$MNT" 2>/dev/null || true
        else
            log_msg "Failed to mount $VDEV read-only"
        fi
        rmdir "$MNT" 2>/dev/null || true
    else
        log_msg "No vendor block device found for libgpt.so staging"
    fi
fi

if [ ! -e /vendor/lib64/libGPreqcancel.so.1 ] && [ -e /vendor/lib64/libGPreqcancel.so ]; then
    ln -sf libGPreqcancel.so /vendor/lib64/libGPreqcancel.so.1 2>/dev/null || true
fi

chmod 0666 /dev/smcinvoke /dev/qseecom /dev/dma_heap/qcom,qseecom /dev/dma_heap/qcom,qseecom-ta 2>/dev/null || true

exec /system/bin/qseecomd
