$(call inherit-product, $(SRC_TARGET_DIR)/product/core_64_bit_only.mk)
$(call inherit-product, $(SRC_TARGET_DIR)/product/generic_system.mk)
$(call inherit-product, vendor/twrp/config/common.mk)

PRODUCT_APEX_SYSTEM_SERVER_JARS += \
    com.android.crashrecovery:service-crashrecovery

PRODUCT_ENFORCE_ARTIFACT_PATH_REQUIREMENTS := false

PRODUCT_PACKAGES += \
    recovery \
    init_second_stage.recovery \
    adbd.recovery \
    linker.recovery \
    shell_and_utilities_recovery

DEVICE_PATH := device/oneplus/benz
$(call inherit-product, $(DEVICE_PATH)/device.mk)

PRODUCT_NAME := twrp_benz
PRODUCT_DEVICE := benz
PRODUCT_BRAND := OnePlus
PRODUCT_MODEL := CPH2613
PRODUCT_MANUFACTURER := OnePlus
PRODUCT_CHECK_PREBUILT_MAX_PAGE_SIZE := false
