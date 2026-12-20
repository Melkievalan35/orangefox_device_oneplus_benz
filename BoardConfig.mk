DEVICE_PATH := device/oneplus/benz

TARGET_ARCH := arm64
TARGET_ARCH_VARIANT := armv8-2a-dotprod
TARGET_CPU_ABI := arm64-v8a
TARGET_CPU_VARIANT := cortex-a76

TARGET_BOARD_PLATFORM := crow
TARGET_BOOTLOADER_BOARD_NAME := crow

BOARD_BOOT_HEADER_VERSION := 4
BOARD_RECOVERYIMAGE_PARTITION_SIZE := 104857600
BOARD_USES_GENERIC_KERNEL_IMAGE := true
BOARD_RAMDISK_USE_LZ4 := true
BOARD_MKBOOTIMG_ARGS += --header_version $(BOARD_BOOT_HEADER_VERSION)


BOARD_FLASH_BLOCK_SIZE := 262144
BOARD_USES_VENDOR_DLKMIMAGE := true
TARGET_COPY_OUT_VENDOR_DLKM := vendor_dlkm
BOARD_VENDOR_DLKMIMAGE_FILE_SYSTEM_TYPE := ext4
BOARD_SUPER_PARTITION_SIZE := 12079595520
BOARD_SUPER_PARTITION_GROUPS := qti_dynamic_partitions
BOARD_QTI_DYNAMIC_PARTITIONS_PARTITION_LIST := system system_ext product vendor vendor_dlkm odm
BOARD_QTI_DYNAMIC_PARTITIONS_SIZE := 12075401216
AB_OTA_UPDATER := true
AB_OTA_PARTITIONS += boot dtbo init_boot odm product recovery system system_ext vbmeta vbmeta_system vendor vendor_dlkm
TARGET_OTA_ASSERT_DEVICE := benz,CPH2613,CPH2613IN,OP5D3FL1

TARGET_RECOVERY_FSTAB := $(DEVICE_PATH)/recovery/root/system/etc/recovery.fstab
TARGET_RECOVERY_PIXEL_FORMAT := RGBX_8888
BOARD_HAS_NO_SELECT_BUTTON := true
BOARD_USES_RECOVERY_AS_BOOT := false
OF_AB_DEVICE_WITH_RECOVERY_PARTITION := 1
TARGET_USERIMAGES_USE_EXT4 := true
TARGET_USERIMAGES_USE_F2FS := true
TARGET_USES_MKE2FS := true
TW_LOAD_VENDOR_MODULES := "adsp_loader_dlkm.ko dwc3-msm.ko phy-msm-ssusb-qmp.ko phy-msm-m31-eusb2.ko phy-msm-snps-eusb2.ko repeater-i2c-eusb2.ko pmic_glink.ko ucsi_glink.ko qcom_glink.ko qcom_glink_smem.ko fsa4480-i2c.ko wcd_usbss_i2c.ko qcom-i2c-pmic.ko spi-msm-geni.ko i2c-msm-geni.ko synaptics_tcm2.ko oplus_bsp_tp_custom.ko oplus_bsp_tp_comon.ko oplus_bsp_tp_notify.ko oplus_bsp_tp_tcm_oncell.ko oplus_bsp_tp_tcm_S3910.ko oplus_bsp_tp_syna_comnon.ko oplus_bsp_tp_gt9966.ko oplus_bsp_tp_gt9916.ko oplus_bsp_tp_goodix_comnon.ko qcom-hv-haptics.ko swr_haptics_dlkm.ko haptic_feedback.ko haptic.ko goodix_ts.ko"
TW_LOAD_VENDOR_MODULES_EXCLUDE_GKI := true

BOARD_USES_METADATA_PARTITION := true
BOARD_USES_QCOM_FBE_DECRYPTION := true
TW_INCLUDE_CRYPTO := true
TW_INCLUDE_CRYPTO_FBE := true
TW_INCLUDE_FBE_METADATA_DECRYPT := true
TW_USE_FSCRYPT_POLICY := 2
OF_DEFAULT_KEYMASTER_VERSION := keymint
TW_FORCE_KEYMASTER_VER := true
# Build-time fallback only (usual OrangeFox/TWRP convention). At runtime the real ROM values are
# applied before keymint-qti starts: prepdecrypt (system/vendor build.prop) and qseecomd-wrapper.sh
# (my_manifest on OnePlus ROMs); hdrsync.sh rewrites the recovery header to match the ROM.
PLATFORM_VERSION := 99.87.36
PLATFORM_VERSION_LAST_STABLE := $(PLATFORM_VERSION)
PLATFORM_SECURITY_PATCH := 2099-12-31
VENDOR_SECURITY_PATCH := $(PLATFORM_SECURITY_PATCH)
BOOT_SECURITY_PATCH := $(PLATFORM_SECURITY_PATCH)

TARGET_SYSTEM_PROP += $(DEVICE_PATH)/system.prop
TARGET_RECOVERY_QCOM_RTC_FIX := true
TW_THEME := portrait_hdpi
TW_BRIGHTNESS_PATH := "/sys/devices/platform/soc/ae00000.qcom,mdss_mdp/backlight/panel0-backlight/brightness"
TW_MAX_BRIGHTNESS := 4095
TW_DEFAULT_BRIGHTNESS := 1200
TW_Y_OFFSET := 80
TW_H_OFFSET := -80
OF_SCREEN_H := 2412
OF_STATUS_H := 80
OF_STATUS_INDENT_LEFT := 48
OF_STATUS_INDENT_RIGHT := 48
TW_EXCLUDE_APEX := true
TW_EXCLUDE_DEFAULT_USB_INIT := true
TW_EXTRA_LANGUAGES := true
TW_NO_SCREEN_BLANK := true
TW_USE_LEGACY_BATTERY_SERVICES := true
TW_USE_TOOLBOX := true
TW_INCLUDE_RESETPROP := true
TW_INCLUDE_LIBRESETPROP := true
TW_INCLUDE_REPACKTOOLS := true
TW_INCLUDE_NTFS_3G := true
TARGET_USES_LOGD := true
TWRP_INCLUDE_LOGCAT := true
ALLOW_MISSING_DEPENDENCIES := true
DISABLE_ARTIFACT_PATH_REQUIREMENTS := true
BUILD_BROKEN_ELF_PREBUILT_PRODUCT_COPY_FILES := true
BUILD_BROKEN_DUP_RULES := true

BOARD_VENDORIMAGE_FILE_SYSTEM_TYPE := ext4
TARGET_COPY_OUT_VENDOR := vendor
BOARD_EXCLUDE_KERNEL_FROM_RECOVERY_IMAGE := true
TARGET_PREBUILT_KERNEL := device/oneplus/benz/prebuilt/Image

BOARD_AVB_ENABLE := true
BOARD_AVB_MAKE_VBMETA_IMAGE_ARGS += --flags 3

TARGET_RECOVERY_DEVICE_MODULES += \
    android.hardware.security.keymint-V2-ndk \
    android.hardware.security.rkp-V3-ndk \
    libdmabufheap \
    libfmq \
    libion \
    libnetutils \
    libqti_keymint_shim

RECOVERY_LIBRARY_SOURCE_FILES += \
    $(TARGET_OUT_SHARED_LIBRARIES)/android.hardware.security.keymint-V2-ndk.so \
    $(TARGET_OUT_SHARED_LIBRARIES)/android.hardware.security.rkp-V3-ndk.so \
    $(TARGET_OUT_SHARED_LIBRARIES)/libdmabufheap.so \
    $(TARGET_OUT_SHARED_LIBRARIES)/libfmq.so \
    $(TARGET_OUT_SHARED_LIBRARIES)/libion.so \
    $(TARGET_OUT_SHARED_LIBRARIES)/libnetutils.so \
    $(TARGET_OUT_SHARED_LIBRARIES)/libqti_keymint_shim.so

BOARD_RECOVERY_IMAGE_PREPARE += ln -sf libGPreqcancel.so $(TARGET_RECOVERY_ROOT_OUT)/vendor/lib64/libGPreqcancel.so.1;
