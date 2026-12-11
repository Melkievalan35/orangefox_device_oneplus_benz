# Inherit 64-bit base & language configs
$(call inherit-product, $(SRC_TARGET_DIR)/product/languages_full.mk)
$(call inherit-product, $(SRC_TARGET_DIR)/product/core_64_bit_only.mk)
$(call inherit-product, $(SRC_TARGET_DIR)/product/base.mk)

# Inherit Virtual A/B & emulated storage
$(call inherit-product, $(SRC_TARGET_DIR)/product/virtual_ab_ota.mk)
$(call inherit-product, $(SRC_TARGET_DIR)/product/emulated_storage.mk)

# Inherit device configuration
$(call inherit-product, device/oneplus/benz/device.mk)

# Inherit TWRP/OrangeFox common configuration
$(call inherit-product, vendor/twrp/config/common.mk)

# Import OrangeFox device variables
$(call inherit-product, device/oneplus/benz/fox_benz.mk)

PRODUCT_DEVICE := benz
PRODUCT_NAME := twrp_benz
PRODUCT_BRAND := OnePlus
PRODUCT_MODEL := CPH2613
PRODUCT_MANUFACTURER := OnePlus
PRODUCT_GMS_CLIENTID_BASE := android-oneplus
