# OrangeFox R12.0_1 (`benz`) Bring-Up Handoff

Use this document when resuming in a new chat or on a new build server.

## 1. Device & Build Target
- **Device:** OnePlus Nord CE 4 (`benz` / `OP5D3FL1` / `CPH2613`, `prjname=23871`)
- **SoC / Board Platform:** `crow` (Qualcomm GKI `5.15.180`, A/B + Virtual A/B dynamic partitions)
- **Partition Constraints:** `recovery_a` / `recovery_b` = `104,857,600` bytes (`100 MiB`), Android boot header `v4`, `KERNEL_SZ=0` (ramdisk-only), `RAMDISK_FMT=lz4_legacy`, `PAGESIZE=4096`.
- **OFOX Source & Lunch Target:** `fox_16.0` (`BP2A.250605.031.A2`, `bootable/recovery` at `39d5a53`), `lunch twrp_benz-bp2a-eng && mka recoveryimage`.
- **Repo & Branch:** `https://github.com/Melkievalan35/orangefox_device_oneplus_benz`, branch `ofox-16.0-benz-r12-fix` (`https://github.com/Melkievalan35/ofox_benzz` remains frozen at `27cad4e` per user request).
- **Pinned Source Manifest:** See `fox_16.0_manifest.xml` (`repo manifest -r`).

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
- **Services, VINTF, Cgroups, `logd`, and KeyMint AIDL (`v4` fix after `ofox_v3` logs):**
  - `ofox_v3` confirmed `adb shell`, `dmesg`, `getprop`, `resetprop`, and `prepdecrypt.sh` (`crypto.ready=1`) work on-device, but recovery still hung on splash because `service_manager` blocked on `keystore2` (`SIGABRT` crash-loop waiting for KeyMint TEE), `logd` crash-looped (`SIGABRT` missing cgroups/task profiles -> `logcat` failed), `hwservicemanager` set `hwservicemanager.disabled=true` (no `/system/etc/vintf/manifest.xml` declaring `android.hidl.manager`, blocking `qseecomd` and `keymint-qti`), `keymint-service-qti` failed dynamic linking (`_ZN4aidl7android8hardware8security7keymint29IRemotelyProvisionedComponent10descriptorE`), and `boot-hal-1-2` exited `1`.
  - Added `recovery/root/system/etc/task_profiles.json` plus `cgroups.recovery.json` and `ld.config.recovery.txt` in `device.mk` (`PRODUCT_PACKAGES`) so `/system/etc/cgroups.json`, `/system/etc/task_profiles.json`, and `/system/etc/ld.config.txt` exist in recovery (`SetupCgroups`, `logd`, and `/linkerconfig/ld.config.txt`).
  - Added framework & device VINTF manifests (`recovery/root/system/etc/vintf/manifest.xml`, `recovery/root/vendor/etc/vintf/manifest.xml`) declaring `android.hidl.manager@1.2`, `android.hardware.boot@1.2`, `android.hardware.gatekeeper@1.0`, and `vendor.qti.hardware.qseecom@1.0` so `hwservicemanager.ready=true` triggers `qseecomd` (`/dev/smcinvoke` + `/dev/dma_heap/qcom,qseecom`) and `servicemanager` has non-null VINTF manifests.
  - Overrode `service keymint-qti` in `recovery/root/init.recovery.qcom.rc` (`override`) with `setenv LD_PRELOAD /system/lib64/android.hardware.security.rkp-V3-ndk.so` (and explicitly added `android.hardware.security.rkp-V3-ndk` in `BoardConfig.mk`).
  - Removed `export OF_DEFAULT_KEYMASTER_VERSION=4.1` from `vendorsetup.sh` and set `OF_DEFAULT_KEYMASTER_VERSION := keymint` + `TW_FORCE_KEYMASTER_VER := true` in `BoardConfig.mk` so legacy `keymaster-4-0-qti` is not triggered alongside KeyMint.
  - Replaced `android.hardware.boot@1.2-impl-qti` with `android.hardware.boot@1.2-impl.recovery` in `device.mk`, moved `start boot-hal-1-2` into `on fs` after `/dev/block/bootdevice` symlink creation so `BootControl::Init()` finds `/misc`, added stripped `recovery/root/vendor/lib64/hw/android.hardware.gatekeeper@1.0-impl-qti.so` (`0` missing deps/symbols), created `/tmp/misc/keystore` in `on early-init`, and removed the 2s `wait /sys/kernel/boot_adsp/boot 2` timeout from `init.recovery.qcom.rc`.
- **QSEECOMD Listener Libraries & `libgpt.so` Runtime Fallback (`v5` fix after `ofox_v4` logs):**
  - `ofox_v4` hardware logs proved `logd`, `hwservicemanager`, `servicemanager`, `vndservicemanager`, `boot-hal-1-2`, `keystore2`, `prepdecrypt.sh` (`crypto.ready=1`), and `keymint-service-qti` (`LD_PRELOAD` `rkp-V3`) now work, while `qseecomd` opened `/dev/smcinvoke` and immediately exited `255` with `Init dlopen(librpmb.so, RLTD_NOW) is failed` -> `ERROR: RPMB_INIT failed`, preventing `vendor.sys.listeners.registered=true` (leaving `keymint-qti` stopped and `recovery` waiting on `IKeystoreService/default`).
  - Staged and stripped (`llvm-strip --strip-unneeded`) `12` verified listener/dependency libraries into `recovery/root/vendor/lib64/`: `librpmb.so`, `libssd.so`, `libspl.so`, `libdrmtime.so`, `libtime_genoff.so`, `libqisl.so`, `libGPreqcancel.so`, `libGPreqcancel_svc.so`, `libops.so`, `libdrm.so`, `libdisplayconfig.qti.so` (from `device/xiaomi/sm84xx-common`), and `vendor.display.config@2.0.so` (from `device/xiaomi/mondrian`). Added `recovery/root/system/etc/event-log-tags` (`34,923` bytes).
  - Disassembly of `recovery/root/system/bin/qseecomd` showed `GPT_INIT` (`libgpt.so`) is also fatal before dropping UID (`setuid(1000)` / `capset`), and `libgpt.so` was not present anywhere in the server build tree. Added `recovery/root/system/bin/qseecomd-wrapper.sh` and an `override` `service qseecomd` in `recovery/root/init.recovery.qcom.rc`: if `/vendor/lib64/libgpt.so` is not already in the ramdisk, the wrapper temporarily mounts stock `vendor` read-only from `/dev/block/bootdevice/by-name/vendor` (or `/dev/block/mapper/vendor*`), copies `libgpt.so` and any missing `DT_NEEDED` libraries into `/vendor/lib64/`, unmounts cleanly, and `exec`s `/system/bin/qseecomd`.

## 4. Verified Build Artifacts (`v5` & Frozen `v4` `-nocrypto` Fallback)
- `OrangeFox-R12.0_1-Unofficial-benz.img` (`v5` main crypto): `104,857,600` bytes (`SHA256: a373bfc2eda2489d0e9cf640877a8a7d0cc1101dfda3b6879dcb12b73473f7b5`, `MD5: aaf0522873e8c7f2b0cd0dc6ca4f3b8b`)
- `OrangeFox-R12.0_1-Unofficial-benz.zip` (`v5` main crypto): `82,712,137` bytes (`SHA256: 0408c07c01a6ce2ba8c49ebc5e4438981fb8a401950a589927724c248b8d8d55`, `MD5: b4506ff4cb552ef4211d75fdfbbc4d74`)
- `OrangeFox-R12.0_1-Unofficial-benz-nocrypto.img`: `104,857,600` bytes (`SHA256: 09e16cf06dda38de11a471e16ef15e69599d200a621568665237e804c06c4b9e`, `MD5: 1cb4947405b3aa92ce2e2cfcde5cd605`) — **verified booting to OrangeFox UI on hardware** (proving v4 header, lz4_legacy, USB/ADB ConfigFS, `378` `/vendor_dlkm` modules, display/DRM, touch, `cgroups.json`/`task_profiles.json`, `ld.config.txt`, and base `init` services all work on device).
- `OrangeFox-R12.0_1-Unofficial-benz-nocrypto.zip`: `81,972,692` bytes (`SHA256: e517685a12a5ede0621c594da9bc3f514f3ecd3cfb16e9564f74315f55582858`, `MD5: 2b91de9e15a7abd7888cac480731cb5b`)
- Verified unpacked `v5` ramdisk (`header_version=4`, `kernel_size=0`, `ramdisk` `75,016,123` bytes LZ4 legacy, decoded `cpio` `207,867,904` bytes): `qseecomd-wrapper.sh` (`0755`), updated `init.recovery.qcom.rc` (`0750`), `event-log-tags`, all `12` QSEECOMD listener/dependency `.so` libraries in `/vendor/lib64/`, and `0` missing `DT_NEEDED` libraries or undefined symbols across `qseecomd`, all listener libraries, `keymint-service-qti` (with `rkp-V3` `LD_PRELOAD`), `gatekeeper@1.0-service-qti`, `gatekeeper@1.0-impl-qti.so`, `vendor.qti.hardware.qseecom@1.0-service`, and `android.hardware.boot@1.2-service`.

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
