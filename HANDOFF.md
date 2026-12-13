# OrangeFox R12.0_1 (`benz`) Bring-Up Handoff

Use this document when resuming in a new chat or on a new build server.

## 1. Device & Build Target
- **Device:** OnePlus Nord CE 4 (`benz` / `OP5D3FL1` / `CPH2613`, `prjname=23871`)
- **SoC / Board Platform:** `crow` (Qualcomm GKI `5.15.180`, A/B + Virtual A/B dynamic partitions)
- **Partition Constraints:** `recovery_a` / `recovery_b` = `104,857,600` bytes (`100 MiB`), Android boot header `v4`, `KERNEL_SZ=0` (ramdisk-only), `RAMDISK_FMT=lz4_legacy`, `PAGESIZE=4096`.
- **OFOX Source & Lunch Target:** `fox_16.0` (`BP2A.250605.031.A2`, `bootable/recovery` at `39d5a53`), `lunch twrp_benz-bp2a-eng && mka recoveryimage`.
- **Repo & Branch:** `https://github.com/Melkievalan35/orangefox_device_oneplus_benz` — branch `ofox-16.0-benz-r12-fix` (main fixes in commit `62468f0`).

## 2. Prior Findings & Hardware Logs Summary
1. **Image format / ABL "Orange State" hang:** Fixed by ramdisk-only `header_version 4` (`BOARD_EXCLUDE_KERNEL_FROM_RECOVERY_IMAGE := true`), `<= 100 MiB`, and `BOARD_RAMDISK_USE_LZ4 := true` (`lz4_legacy`).
2. **Earlier `R12.0_1` (`2026-12-13 09:21`, SHA256 `DD5E7149...`) symptom:** Passed Orange State, displayed the OrangeFox splash logo, then hung without enumerating USB ADB. XBL logs (`xbl_sc_logs`) showed only manual `PSHOLD` resets (no kernel panic/watchdog, empty `pstore` / `/proc/last_kmsg`).
3. **Working `R11.1` reference (`2024-05-01`) behavior:**
   - **Slot `_a` (`working_recovery.log` / `recovery_dmesg.txt` / `recovery_getprop.txt`):** Booted to UI, ADB worked (`sys.usb.configfs=1`, `ro.boot.usbcontroller=a600000.dwc3`, `a600000.ssusb/mode = peripheral`), `/metadata` (`sda10`) mounted as `f2fs`, `/data` (`sda14` -> `dm-34`) and user `0` decrypted cleanly even with `SETPATCH=false` (`99.87.36` / `2099-12-31`). Logical super partitions on `_a` failed ext4/erofs mount (`Invalid argument` / corrupted `odm` erofs).
   - **Slot `_b` (`recovery.log` / `dmesg.txt`):** Logical partitions mounted cleanly (`erofs`/`ext4`) and UI reached `main`, but `/data` (`dm-34`) failed to mount with `F2FS Magic Mismatch` (suspected wrapped-key / `SETPATCH` / slot ROM mismatch, unverified).

## 3. Fixes Applied in `ofox-16.0-benz-r12-fix` (`62468f0`)
- **USB / ADB ConfigFS:**
  - Added `recovery/root/init.recovery.usb.rc` (mounts `configfs`, creates `/config/usb_gadget/g1` + `/dev/usb-ffs/{adb,mtp,fastboot}`, sets `sys.usb.configfs=1`, switches `/sys/bus/platform/devices/${ro.boot.usb.dwc3_msm:-a600000.ssusb}/mode` to `peripheral` on `ro.boot.usbcontroller=*`).
  - Set `TW_EXCLUDE_DEFAULT_USB_INIT := true` in `BoardConfig.mk` so `bootable/recovery/etc/Android.mk` does not install the legacy `android_usb` rc.
- **Kernel Modules (`/vendor_dlkm/lib/modules`):**
  - Restored and stripped (`llvm-strip --strip-unneeded`) all `378` `.ko` modules (`103.26 MiB` uncompressed) into `recovery/root/vendor_dlkm/lib/modules/`.
  - Rewrote `modules.dep` paths to `/vendor_dlkm/lib/modules/` and generated dependency-ordered `modules.load` / `modules.load.recovery` (`378` entries, `6,811` bytes, including `dwc3-msm.ko`, `pmic_glink.ko`, `ucsi_glink.ko`, `qcom_glink.ko`, `msm_drm.ko`, touch, haptics).
  - Removed the partial `/vendor/lib/modules` subset and updated `TW_LOAD_VENDOR_MODULES` in `BoardConfig.mk`.
- **Board, Crypto & Display/Battery Config:**
  - `BoardConfig.mk`: set `TARGET_BOARD_PLATFORM := crow`, `TARGET_BOOTLOADER_BOARD_NAME := crow`, `TW_NO_SCREEN_BLANK := true`, `TW_USE_LEGACY_BATTERY_SERVICES := true`, `TARGET_RECOVERY_QCOM_RTC_FIX := true`, `OF_SCREEN_H := 2412`, `OF_STATUS_H := 80`, `TARGET_SYSTEM_PROP += $(DEVICE_PATH)/system.prop`.
  - `system.prop`: added `ro.board.api_level=31`, `ro.board.first_api_level=31`, `ro.charger.enable_suspend=1`, `external_storage.*`, `ro.crypto.allow_encrypt_override=true`, `ro.crypto.dm_default_key.options_format.version=2`, `ro.crypto.volume.filenames_mode=aes-256-cts`, `ro.crypto.volume.metadata.method=dm-default-key`, `vendor.gatekeeper.disable_spu=true`, `vendor.usb.use_ffs_mtp=1`.
  - `vendorsetup.sh`: added `OP5D3FL1` to `TARGET_DEVICE_ALT`.
  - `recovery/root/init.recovery.qcom.rc`: mounts `/firmware` (`modem${ro.boot.slot_suffix}`), enables `force_sysfs_fallback`, writes `1` to `/sys/kernel/boot_adsp/boot`.
- **Shell, Symlinks & `/sbin` Permissions (`v2` splash hang + `adb shell` fix):**
  - `twrp_benz.mk`: added `shell_and_utilities_recovery` (`sh.recovery` at `/system/bin/sh`, `toybox_recovery`, `toolbox.recovery`, `ziptool.recovery`) so `adb shell`, `system()`/`popen()`, and `/system/bin/{chmod,getprop,setprop,grep,sed,mount,...}` symlinks exist.
  - `BoardConfig.mk`: set `TW_USE_TOOLBOX := true`.
  - `recovery/root/init.recovery.qcom.rc`: added `on early-init` `chmod 0755` for `/sbin/bash`, `/sbin/foxstart.sh`, `/sbin/magiskboot`, `/sbin/gnused`, `/sbin/gnutar`, `/sbin/zstd`, `/sbin/decrypt` (working around `mkbootfs` `fs_config` giving `sbin/*` `0644` so `prepdecrypt.sh` `#!/sbin/sh` and `TWFunc::Exec_Cmd` work immediately).
- **Fstab & `twrp.flags`:**
  - Updated `/data` in `recovery/root/system/etc/recovery.fstab` with `gc_merge` and `sysfs_path=/sys/devices/platform/soc/1d84000.ufshc` (kept `/metadata` as `f2fs` per `sda10` dmesg).
  - Added `recovery/root/system/etc/twrp.flags`.

## 4. Verified Build Artifacts (`62468f0`)
- `OrangeFox-R12.0_1-Unofficial-benz.img`: `104,857,600` bytes (`SHA256: 40162bbeddd11b7b2fffa96771578ec821c0693751f86413117c2c027b3aa1fb`, `MD5: 8262c827242a9237daff50bc0a738f34`)
- `OrangeFox-R12.0_1-Unofficial-benz.zip`: `83,115,334` bytes (`SHA256: 9c5b5b2a6b49143cdba1927a0b41dda6f5efe5c2e70cd9304b595a8e713b161b`, `MD5: ef411bd2f419ca9a14ced69dce8d402b`)
- Verified unpacked ramdisk (`ramdisk_sz=75,507,827` bytes LZ4 legacy): ConfigFS `init.recovery.usb.rc`, `init.recovery.qcom.rc` (`on early-init` `chmod 0755 /sbin/*`), `init.recovery.qcom_decrypt.rc`, `/system/bin/sh` (`sh.recovery`), `toybox_recovery` + `toolbox.recovery` symlinks (`chmod`, `getprop`, `setprop`, `grep`, `sed`, `mount`, etc.), `prop.default`, `recovery.fstab`, `twrp.flags`, `378` `.ko` files in `/vendor_dlkm/lib/modules`, `/sbin` OFox scripts/binaries, and `0` missing ELF deps across `331` binaries/libs.

## 5. Open / Unverified Items & Next Steps
1. **Test new build on hardware:**
   ```bash
   fastboot flash recovery_a OrangeFox-R12.0_1-Unofficial-benz.img
   fastboot flash recovery_b OrangeFox-R12.0_1-Unofficial-benz.img
   fastboot reboot recovery
   ```
2. **Collect runtime logs if UI or `/data` decryption fails:**
   ```bash
   adb shell dmesg > dmesg.txt
   adb pull /tmp/recovery.log recovery.log
   adb logcat -b all -d > logcat_all.txt
   adb shell getprop > getprop.txt
   adb shell dmsetup table > dmsetup.txt
   ```
3. **Notes for follow-up debugging if needed:**
   - **Common `bootable/recovery/etc/init.rc:43-44`:** Still contains `rmdir /sbin` + `symlink /system/bin /sbin` (untouched because it lives outside `device/oneplus/benz`). On Linux `rmdir /sbin` fails harmlessly with `ENOTEMPTY` when `/sbin` is populated, leaving `/sbin` intact, though patching `bootable/recovery/etc/init.rc` can remove the warning cleanly.
   - **`/data` decryption (`prepdecrypt.setpatch`):** `init.recovery.qcom.rc` currently sets `prepdecrypt.setpatch false` (`99.87.36` / `2099-12-31`). If `logcat` shows `keymint`/`keystore2`/`vold` unwrap errors or `dm-34` `F2FS Magic Mismatch`, test matching the installed ROM's `ro.build.version.release` / `security_patch` (`prepdecrypt.setpatch true`) and inspect `dmsetup table` on `dm-34` vs Android runtime.
