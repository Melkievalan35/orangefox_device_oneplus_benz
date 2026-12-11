#!/system/bin/sh

mkdir -p /vendor/firmware_mnt
SLOT=$(getprop ro.boot.slot_suffix)
if [ -b "/dev/block/bootdevice/by-name/modem${SLOT}" ]; then
    mount -t vfat -o ro,shortname=lower /dev/block/bootdevice/by-name/modem${SLOT} /vendor/firmware_mnt
elif [ -b "/dev/block/by-name/modem${SLOT}" ]; then
    mount -t vfat -o ro,shortname=lower /dev/block/by-name/modem${SLOT} /vendor/firmware_mnt
fi

for i in $(seq 1 20); do
    if [ -e /dev/smcinvoke ] || [ -e /dev/qseecom ]; then
        break
    fi
    sleep 0.25
done

setprop crypto.ready 1
exit 0
