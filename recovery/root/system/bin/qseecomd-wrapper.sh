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

# OnePlus/Oplus ROMs: the effective ro.build.version.release, ro.build.version.security_patch and
# ro.vendor.build.security_patch come from my_manifest<slot>/build.prop, which overrides the frozen
# stock vendor (13 / 2025-12-01 on OOS 17). keymint-qti reads these props, and with the vendor values
# the metadata key needs an upgrade the TA refuses (-62 -> -38). This runs after prepdecrypt
# (qseecomd starts on crypto.ready=1) and before keymint-qti (started once qseecomd registers its
# listeners). Skipped cleanly on ROMs without my_manifest.
apply_my_manifest_props() {
    SLOT="$(getprop ro.boot.slot_suffix)"
    MDEV=""
    for _i in 1 2 3 4 5 6 7 8 9 10; do
        for cand in "/dev/block/mapper/my_manifest${SLOT}" "/dev/block/mapper/my_manifest"; do
            [ -e "$cand" ] && { MDEV="$cand"; break; }
        done
        [ -n "$MDEV" ] && break
        sleep 0.2
    done
    [ -z "$MDEV" ] && { log_msg "No my_manifest partition; keeping prepdecrypt props"; return; }

    MMNT="/tmp/my_manifest_ro"
    mkdir -p "$MMNT"
    if ! mount -t erofs -o ro "$MDEV" "$MMNT" 2>/dev/null && ! mount -t ext4 -o ro "$MDEV" "$MMNT" 2>/dev/null; then
        log_msg "Failed to mount $MDEV read-only"
        rmdir "$MMNT" 2>/dev/null
        return
    fi
    MPROP=""
    for f in "$MMNT/build.prop" "$MMNT/etc/build.prop"; do
        [ -f "$f" ] && { MPROP="$f"; break; }
    done
    if [ -n "$MPROP" ]; then
        RESETPROP="$(command -v resetprop 2>/dev/null)"
        for key in ro.build.version.release ro.build.version.security_patch ro.vendor.build.security_patch; do
            # Last definition wins, as when the ROM loads its props.
            val="$(grep "^${key}=" "$MPROP" 2>/dev/null | tail -n 1 | cut -d= -f2- | tr -d '\r')"
            [ -z "$val" ] && continue
            if [ -n "$RESETPROP" ]; then
                "$RESETPROP" "$key" "$val" 2>/dev/null
            else
                setprop "$key" "$val" 2>/dev/null
            fi
            log_msg "my_manifest override: $key=$val (now $(getprop "$key"))"
        done
        # foxstart.sh reads ro.build.version.release later; keep its copy in step.
        val="$(getprop ro.build.version.release)"
        [ -n "$val" ] && setprop orangefox.system.release "$val" 2>/dev/null
    else
        log_msg "No build.prop in $MDEV"
    fi
    umount "$MMNT" 2>/dev/null || true
    rmdir "$MMNT" 2>/dev/null || true
}
apply_my_manifest_props

# qseecomd's RPMB listener runs as system; the UFS RPMB BSG node must be system-owned
# (stock ueventd: /dev/0:0:0:49476 0600 system system). Without it upgrade_key fails (-8).
for n in /dev/0:0:0:49476 /dev/bsg/0:0:0:49476; do
    if [ -e "$n" ]; then
        chown system:system "$n" 2>/dev/null && chmod 0600 "$n" 2>/dev/null
        log_msg "RPMB node $n -> $(ls -l "$n" 2>/dev/null | cut -d' ' -f1-4)"
    fi
done

exec /system/bin/qseecomd
