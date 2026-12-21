# OrangeFox Recovery for OnePlus Nord CE 4 (benz)

Unofficial **OrangeFox R12.0_1** device tree for the **OnePlus Nord CE 4** (`benz`), built on the `fox_16.0` source.

**Current release: V2.** Data decryption, A/B slot switching, Init Boot flashing and USB OTG all work, and were tested on real phones.

> ⚠️ This is an unofficial build. Flashing a custom recovery needs an unlocked bootloader, and you do it at your own risk. Keep a copy of your stock `recovery.img`.

---

## Device

| | |
|---|---|
| Device | OnePlus Nord CE 4 |
| Codename | `benz` |
| Models | `CPH2613`, `CPH2613IN`, `OP5D3FL1` |
| SoC | Qualcomm Snapdragon 7 Gen 3 (SM7550, `crow`) |
| Kernel | GKI 5.15 (recovery boots your ROM's own kernel) |
| Partitions | A/B, dynamic partitions, `init_boot`, `vendor_boot` |
| Recovery image | Boot header v4, ramdisk only |

## Tested on

- OxygenOS 16 (stock)
- ColorOS 17 port
- AOSP-based custom ROMs, Android 16 and 17

## Status

### Working

- Booting and the OrangeFox UI
- `/data` decryption (FBE)
- Flashing ROM zips, images and `init_boot`
- A/B slot switching, also after flashing a ROM zip
- Backup and restore
- ADB, sideload and fastbootd
- MTP
- USB OTG (FAT32, exFAT, NTFS)

### Known issues

- **MicroSD card is not detected in recovery.** It works normally in Android.
- Time and battery stats can be wrong in recovery.
- FAT32 drives can't hold files over 4 GB; use exFAT or NTFS for big backups.

## What's new in V2

- **USB OTG fixed.** Plug in the drive, then open Mount or the file manager to mount it. Also fixed on ROMs where the USB-C processor never started (for example stock OxygenOS 16).
- **A/B slot switching fixed.** Switching slots in recovery now really changes the boot slot, and flashing a ROM zip then rebooting boots into the new slot.
- **Init Boot added.** Flash and back up `init_boot` from recovery, for example a Magisk or KernelSU patched image (Install → Image → Init Boot).
- **ROM zip device check fixed.** Zips made for `benz`, `CPH2613`, `CPH2613IN` and `OP5D3FL1` now install.
- **fastbootd works** (USB comes up in fastbootd).

## Download

Get the latest `.img` and `.zip` from the [Releases](../../releases) page. Each release lists the SHA256 of both files; check them before flashing.

## Install

### First install (from a PC)

1. Unlock the bootloader.
2. Reboot to the bootloader:
   ```bash
   adb reboot bootloader
   ```
3. Flash the image to **both** recovery slots:
   ```bash
   fastboot flash recovery_a OrangeFox-R12.0_1-Unofficial-benz.img
   fastboot flash recovery_b OrangeFox-R12.0_1-Unofficial-benz.img
   ```
4. Boot into recovery:
   ```bash
   fastboot reboot recovery
   ```

> The first boot of OrangeFox reboots **twice** to match versions. This is normal; don't panic.

### Updating (from OrangeFox)

Copy the new `.zip` to the phone and flash it from OrangeFox's file manager.

## USB OTG tips

- Plug the drive in, then open **Mount** or the **file manager**. It shows up as **USB Storage**.
- Unplug the PC first: the USB-C port can't be connected to a PC and a drive at the same time.
- OrangeFox uses your ROM's kernel. **If OTG doesn't work in your ROM (Android), it won't work in OrangeFox either.** Try another adapter or drive in Android first.

## Building

1. Sync the OrangeFox `fox_16.0` source. Follow the [OrangeFox sync instructions](https://gitlab.com/OrangeFox/sync).
2. Clone this tree:
   ```bash
   git clone -b ofox-16.0-benz-r12-v6 https://github.com/Melkievalan35/orangefox_device_oneplus_benz device/oneplus/benz
   ```
3. Build:
   ```bash
   source build/envsetup.sh && lunch twrp_benz bp2a eng && mka recoveryimage
   ```
4. The output is in `out/target/product/benz/`: `OrangeFox-R12.0_1-Unofficial-benz.img` and `.zip`.

**Notes:**

- `vendorsetup.sh` applies the patches in `patches/` automatically. They move OrangeFox's temporary files to a per-user `/tmp/fox-<uid>` folder, so builds also work on shared build servers.
- [HANDOFF.md](HANDOFF.md) documents every fix in this tree, why it was needed, and how it was tested.

## Reporting a problem

Please include:

- the recovery log: **Menu → Save log**, or `adb pull /tmp/recovery.log`;
- the build date: `adb shell getprop ro.build.date`;
- your ROM, and the active slot: `adb shell getprop ro.boot.slot_suffix`.

For USB OTG problems, also say whether the drive and adapter work in Android.

## Credits

- [OrangeFox Recovery Project](https://gitlab.com/OrangeFox)
- [TeamWin Recovery Project](https://github.com/TeamWin)
- Everyone who tested the builds and sent logs
