#!/system/bin/sh
# Keep this recovery's version values equal to the installed ROM's, so /data
# can be decrypted on any ROM (OOS or custom) without rebuilding recovery.
#
# Why: the QTI KeyMint TA takes the OS version and patch levels only from the
# bootloader (ABL), which reads them from the image it boots: the boot header
# os_version field and the AVB props (com.android.build.boot.*). Android's
# keymint_set_version is rejected (-40). If recovery reports other values than
# the ROM boots with, the TA wants to upgrade the /data key (-62), refuses (-8),
# and /data stays locked.
#
# What, all inside this recovery<slot> partition only:
#  1. header os_version/os_patch_level  <- active init_boot (or boot) header
#  2. AVB footer props boot.security_patch / boot.os_version
#                                       <- active vbmeta (or boot footer), only
#                                          when the new value has the same length
#  3. AVB footer hash digest            <- recomputed after the header change
#     (the footer is unsigned, Algorithm NONE, so nothing else needs re-signing)
# Then read everything back and reboot to recovery once. No loop: after the
# write the values match; a failed write or read-back never reboots.
#
# Must stay POSIX sh / mksh (32-bit arithmetic): every number here is < 2^31.

TAG="hdrsync"
LOGFILE="${HDRSYNC_LOG:-/tmp/recovery.log}"
BYNAME="${HDRSYNC_BYNAME:-/dev/block/bootdevice/by-name}"
TMPD="${HDRSYNC_TMP:-/tmp/hdrsync}"
SLOT="$(getprop ro.boot.slot_suffix)"
mkdir -p "$TMPD"

log_msg() {
    echo "I:$TAG: $1" >> "$LOGFILE" 2>/dev/null
    log -t "$TAG" "$1" 2>/dev/null
}

if [ "$(getprop ofox.hdrsync.disable)" = "1" ]; then
    log_msg "disabled by ofox.hdrsync.disable=1"
    exit 0
fi

# ---------- byte helpers ----------
hexat() { od -A n -t x1 -j "$2" -N "$3" "$1" 2>/dev/null | tr -d ' \n'; }
be_num() { _h="$(hexat "$1" "$2" "$3")"; [ -n "$_h" ] && echo $((0x$_h)); }
le_u32() { od -A n -t u4 -j "$2" -N 4 "$1" 2>/dev/null | tr -d ' \n'; }
str_at() { dd if="$1" bs=1 skip="$2" count="$3" 2>/dev/null; }
part_size() { blockdev --getsize64 "$1" 2>/dev/null || stat -c %s "$1" 2>/dev/null; }
hex_to_bin() {  # $1 = hex string, writes raw bytes to stdout
    _x="$1"
    while [ -n "$_x" ]; do
        _r="${_x#??}"; _b="${_x%"$_r"}"; _x="$_r"
        printf "\\$(printf %03o $((0x$_b)))"
    done
}
decode() {
    _v=$1
    echo "$(( (_v >> 25) & 127 )).$(( (_v >> 18) & 127 )).$(( (_v >> 11) & 127 )) / $(( ((_v >> 4) & 127) + 2000 ))-$(( _v & 15 ))"
}

# ---------- boot header ----------
# echo "<offset> <os_version> <header_version>" for partition $1
hdr_osver() {
    _dev="$BYNAME/$1"
    [ -e "$_dev" ] || return 1
    _f="$TMPD/$1.hdr"
    dd if="$_dev" of="$_f" bs=64 count=1 2>/dev/null || return 1
    [ "$(dd if="$_f" bs=8 count=1 2>/dev/null)" = "ANDROID!" ] || return 1
    _hv="$(le_u32 "$_f" 40)"
    if [ -n "$_hv" ] && [ "$_hv" -ge 3 ] && [ "$_hv" -le 16 ]; then _off=16; else _off=44; fi
    _v="$(le_u32 "$_f" "$_off")"
    [ -n "$_v" ] || return 1
    echo "$_off $_v $_hv"
}

# ---------- AVB ----------
# Copy the vbmeta blob of partition $1 to $TMPD/$1.vbm.
# For a footer image, sets VBM_OFF (blob offset in the partition) and
# ORIG_SIZE. For a vbmeta partition, VBM_OFF=0.
avb_blob() {
    _dev="$BYNAME/$1"; _out="$TMPD/$1.vbm"
    VBM_OFF=""; ORIG_SIZE=""
    [ -e "$_dev" ] || return 1
    if [ "$(dd if="$_dev" bs=4 count=1 2>/dev/null)" = "AVB0" ]; then
        dd if="$_dev" of="$_out" bs=4096 count=16 2>/dev/null || return 1
        VBM_OFF=0
        return 0
    fi
    _sz="$(part_size "$_dev")"
    [ -n "$_sz" ] && [ "$_sz" -ge 4096 ] || return 1
    _ft="$TMPD/$1.ftr"
    dd if="$_dev" of="$_ft" bs=64 skip=$(( _sz / 64 - 1 )) count=1 2>/dev/null || return 1
    [ "$(dd if="$_ft" bs=4 count=1 2>/dev/null)" = "AVBf" ] || return 1
    ORIG_SIZE="$(be_num "$_ft" 12 8)"
    VBM_OFF="$(be_num "$_ft" 20 8)"
    _vsz="$(be_num "$_ft" 28 8)"
    [ -n "$VBM_OFF" ] && [ -n "$_vsz" ] || return 1
    [ $(( VBM_OFF % 4096 )) -eq 0 ] || return 1
    dd if="$_dev" of="$_out" bs=4096 skip=$(( VBM_OFF / 4096 )) count=$(( (_vsz + 4095) / 4096 )) 2>/dev/null || return 1
    return 0
}

# List descriptors of blob $1, one per line:
#   prop <key> <value_off> <value_len>
#   hash <partition> <image_size> <salt_off> <salt_len> <digest_off> <digest_len>
avb_scan() {
    _b="$1"
    [ "$(dd if="$_b" bs=4 count=1 2>/dev/null)" = "AVB0" ] || return 1
    _auth="$(be_num "$_b" 12 8)"; _dofs="$(be_num "$_b" 96 8)"; _dsz="$(be_num "$_b" 104 8)"
    _p=$(( 256 + _auth + _dofs )); _end=$(( _p + _dsz ))
    _n=0
    while [ "$_p" -lt "$_end" ] && [ "$_n" -lt 64 ]; do
        _tag="$(be_num "$_b" "$_p" 8)"; _nbf="$(be_num "$_b" $(( _p + 8 )) 8)"
        [ -n "$_tag" ] && [ -n "$_nbf" ] || return 1
        if [ "$_tag" -eq 0 ]; then
            _kl="$(be_num "$_b" $(( _p + 16 )) 8)"; _vl="$(be_num "$_b" $(( _p + 24 )) 8)"
            _k="$(str_at "$_b" $(( _p + 32 )) "$_kl")"
            echo "prop $_k $(( _p + 32 + _kl + 1 )) $_vl"
        elif [ "$_tag" -eq 2 ]; then
            _is="$(be_num "$_b" $(( _p + 16 )) 8)"
            _pl="$(be_num "$_b" $(( _p + 56 )) 4)"; _sl="$(be_num "$_b" $(( _p + 60 )) 4)"
            _gl="$(be_num "$_b" $(( _p + 64 )) 4)"
            _d=$(( _p + 132 ))
            _pn="$(str_at "$_b" "$_d" "$_pl")"
            echo "hash $_pn $_is $(( _d + _pl )) $_sl $(( _d + _pl + _sl )) $_gl"
        fi
        _p=$(( _p + 16 + _nbf )); _n=$(( _n + 1 ))
    done
    return 0
}

# Value of prop $2 in partition $1's vbmeta (prints value, or nothing)
avb_prop() {
    avb_blob "$1" || return 1
    avb_scan "$TMPD/$1.vbm" | while read -r _t _k _o _l; do
        [ "$_t" = "prop" ] && [ "$_k" = "$2" ] && str_at "$TMPD/$1.vbm" "$_o" "$_l" && break
    done
}

# ---------- 1. log what we see ----------
for p in "init_boot$SLOT" "boot$SLOT" "recovery$SLOT"; do
    r="$(hdr_osver "$p")"
    if [ -n "$r" ]; then
        set -- $r
        log_msg "$p: header v$3, os_version=$2 ($(decode "$2"))"
    else
        log_msg "$p: no Android boot header"
    fi
done
for p in "vbmeta$SLOT" "boot$SLOT" "init_boot$SLOT" "recovery$SLOT"; do
    for k in com.android.build.boot.security_patch com.android.build.boot.os_version; do
        v="$(avb_prop "$p" "$k")"
        [ -n "$v" ] && log_msg "$p avb: $k=$v"
    done
done
if avb_blob "vbmeta$SLOT"; then
    if avb_scan "$TMPD/vbmeta$SLOT.vbm" | grep -q '^hash recovery '; then
        log_msg "vbmeta$SLOT has its own recovery hash descriptor (recovery footer props may be ignored by ABL)"
    fi
fi

# ---------- 2. wanted values ----------
SRC=""; SRCV=""
if [ "$(getprop ofox.hdrsync.source)" != "boot" ]; then
    r="$(hdr_osver "init_boot$SLOT")"
    if [ -n "$r" ]; then set -- $r; [ "$2" != "0" ] && SRC="init_boot$SLOT" && SRCV="$2"; fi
fi
if [ -z "$SRC" ]; then
    r="$(hdr_osver "boot$SLOT")"
    if [ -n "$r" ]; then set -- $r; [ "$2" != "0" ] && SRC="boot$SLOT" && SRCV="$2"; fi
fi

WANT_SPL=""; WANT_OSV=""; PSRC=""
for p in "vbmeta$SLOT" "boot$SLOT"; do
    s="$(avb_prop "$p" com.android.build.boot.security_patch)"
    if [ -n "$s" ]; then
        WANT_SPL="$s"; WANT_OSV="$(avb_prop "$p" com.android.build.boot.os_version)"; PSRC="$p"
        break
    fi
done

REC="recovery$SLOT"
RDEV="$BYNAME/$REC"
r="$(hdr_osver "$REC")"
if [ -z "$r" ]; then
    log_msg "$REC has no Android boot header; not touching it"
    exit 0
fi
set -- $r; ROFF=$1; RV=$2

# ---------- 3. plan ----------
DO_HDR=0
if [ -n "$SRC" ] && [ "$RV" != "$SRCV" ]; then
    DO_HDR=1
    log_msg "header: $REC has $(decode "$RV"), $SRC has $(decode "$SRCV")"
elif [ -z "$SRC" ]; then
    log_msg "no usable os_version in init_boot/boot; header left as is"
fi

PROP_EDITS=""   # lines "<key> <value_off> <len> <value>"
HAVE_FOOTER=0
HASH_LINE=""
if avb_blob "$REC"; then
    HAVE_FOOTER=1
    R_VBM_OFF="$VBM_OFF"
    avb_scan "$TMPD/$REC.vbm" > "$TMPD/rec.desc"
    HASH_LINE="$(grep '^hash recovery ' "$TMPD/rec.desc" | head -n 1)"
    for pair in "com.android.build.boot.security_patch=$WANT_SPL" "com.android.build.boot.os_version=$WANT_OSV"; do
        k="${pair%%=*}"; want="${pair#*=}"
        [ -n "$want" ] || continue
        line="$(grep "^prop $k " "$TMPD/rec.desc" | head -n 1)"
        [ -n "$line" ] || continue
        set -- $line; off=$3; len=$4
        cur="$(str_at "$TMPD/$REC.vbm" "$off" "$len")"
        [ "$cur" = "$want" ] && continue
        if [ "${#want}" -ne "$len" ]; then
            log_msg "avb: $k is '$cur' and $PSRC has '$want' (different length; left as is)"
            continue
        fi
        log_msg "avb: $k '$cur' -> '$want' (from $PSRC)"
        PROP_EDITS="$PROP_EDITS
$k $off $len $want"
    done
else
    log_msg "$REC has no AVB footer"
fi

if [ "$DO_HDR" -eq 0 ] && [ -z "$PROP_EDITS" ]; then
    log_msg "$REC already matches the ROM; nothing to do"
    exit 0
fi

# ---------- 4. write ----------
fail() { log_msg "$1; not rebooting"; exit 1; }

if [ "$DO_HDR" -eq 1 ]; then
    hex_to_bin "$(printf %08x "$SRCV" | sed 's/\(..\)\(..\)\(..\)\(..\)/\4\3\2\1/')" > "$TMPD/osv.bin"
    dd if="$TMPD/osv.bin" of="$RDEV" bs=1 seek="$ROFF" count=4 conv=notrunc 2>/dev/null || fail "header write failed"
fi

if [ -n "$PROP_EDITS" ]; then
    echo "$PROP_EDITS" | while read -r k off len want; do
        [ -n "$k" ] || continue
        printf %s "$want" > "$TMPD/prop.bin"
        dd if="$TMPD/prop.bin" of="$RDEV" bs=1 seek=$(( R_VBM_OFF + off )) count="$len" conv=notrunc 2>/dev/null || exit 1
    done || fail "avb prop write failed"
fi

if [ "$DO_HDR" -eq 1 ] && [ -n "$HASH_LINE" ]; then
    set -- $HASH_LINE; img=$3; soff=$4; slen=$5; doff=$6; dlen=$7
    if [ "$dlen" -eq 32 ]; then
        str_at "$TMPD/$REC.vbm" "$soff" "$slen" > "$TMPD/salt.bin"
        sync
        dig="$( { cat "$TMPD/salt.bin"; head -c "$img" "$RDEV"; } | sha256sum | cut -c1-64)"
        [ ${#dig} -eq 64 ] || fail "sha256 failed"
        hex_to_bin "$dig" > "$TMPD/dig.bin"
        dd if="$TMPD/dig.bin" of="$RDEV" bs=1 seek=$(( R_VBM_OFF + doff )) count=32 conv=notrunc 2>/dev/null || fail "digest write failed"
        log_msg "avb: recovery hash refreshed"
    else
        log_msg "avb: hash digest is $dlen bytes, not sha256; left as is"
    fi
fi
sync

# ---------- 5. read back ----------
r="$(hdr_osver "$REC")"; set -- $r
if [ "$DO_HDR" -eq 1 ] && [ "$2" != "$SRCV" ]; then fail "header read-back gave $2, expected $SRCV"; fi
if [ -n "$PROP_EDITS" ]; then
    echo "$PROP_EDITS" | while read -r k off len want; do
        [ -n "$k" ] || continue
        got="$(avb_prop "$REC" "$k")"
        [ "$got" = "$want" ] || exit 1
    done || fail "avb prop read-back mismatch"
fi

log_msg "$REC updated to match the ROM; rebooting to recovery"
sleep 1
setprop sys.powerctl reboot,recovery
exit 0
